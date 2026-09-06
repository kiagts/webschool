import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/setting/id_card_template_model.dart';
import 'package:skulhub/models/setting/id_card_global_template_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/services/academy_service.dart';

class IdCardPrintItem {
  final String id;
  final String userId;
  final String name;
  final String idNumber;
  final String subLabel;
  final String? imageUrl;

  IdCardPrintItem({
    required this.id,
    required this.userId,
    required this.name,
    required this.idNumber,
    required this.subLabel,
    this.imageUrl,
  });
}

class StudentIdCardPrintController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find();

  final template = Rxn<IdCardTemplateModel>();
  final activeSide = 'front'.obs;

  // State internal identifier for element selection
  final selectedElement = 'select_element_placeholder'.obs;

  final targetCategory = 'student'.obs;

  final selectedClassIdsToPrint = <String>[].obs;
  final availableStudentsForPrint = <StudentAdmissionModel>[].obs;
  final selectedStudentIdsToPrint = <String>[].obs;
  final isFetchingStudents = false.obs;
  final searchStudentQuery = ''.obs;

  final availableStaffForPrint = <UserModel>[].obs;
  final selectedStaffIdsToPrint = <String>[].obs;
  final isFetchingStaff = false.obs;
  final searchStaffQuery = ''.obs;

  List<StudentAdmissionModel> get filteredStudentsForPrint {
    if (searchStudentQuery.value.isEmpty) {
      return availableStudentsForPrint;
    }
    return availableStudentsForPrint.where((student) {
      return (student.name ?? '').toLowerCase().contains(searchStudentQuery.value.toLowerCase());
    }).toList();
  }

  List<UserModel> get filteredStaffForPrint {
    if (searchStaffQuery.value.isEmpty) {
      return availableStaffForPrint;
    }
    return availableStaffForPrint.where((u) {
      final matchName = (u.name ?? '').toLowerCase().contains(searchStaffQuery.value.toLowerCase());
      final matchId = (u.regId ?? '').toLowerCase().contains(searchStaffQuery.value.toLowerCase());
      return matchName || matchId;
    }).toList();
  }

  final printFront = true.obs;
  final printBack = true.obs;

  final isPrinting = false.obs;
  final isUploadingBg = false.obs;
  final printProgress = 0.obs;
  final printTotal = 0.obs;

  final availableClassroomsForPrint = <ClassroomModel>[].obs;
  final globalTemplates = <IdCardGlobalTemplateModel>[].obs;

  late PageController pageController;

  @override
  void onInit() {
    super.onInit();
    pageController = PageController(initialPage: 0);
    fetchGlobalTemplates();
  }

  @override
  void onClose() {
    pageController.dispose();
    super.onClose();
  }

  IdCardLayoutModel get activeLayout {
    if (template.value == null) return IdCardLayoutModel.defaultFrontVertical();
    if (template.value!.activeOrientation == 'vertical') {
      return activeSide.value == 'front' ? template.value!.verticalFront : template.value!.verticalBack;
    } else {
      return activeSide.value == 'front' ? template.value!.horizontalFront : template.value!.horizontalBack;
    }
  }

  void refreshTemplate() => template.refresh();

  void setTargetCategory(String category) {
    if (targetCategory.value == category) return;
    targetCategory.value = category;
    if (category == 'teacher' || category == 'staff') {
      fetchStaffForPrint(category);
    }
  }

  void switchOrientation(String newOrientation) {
    if (template.value != null && template.value!.activeOrientation != newOrientation) {
      template.value!.activeOrientation = newOrientation;
      _resetSelectedElementIfOutOfBounds();
      refreshTemplate();
    }
  }

  void switchSide(int pageIndex) {
    activeSide.value = pageIndex == 0 ? 'front' : 'back';
    _resetSelectedElementIfOutOfBounds();
    refreshTemplate();
  }

  void _resetSelectedElementIfOutOfBounds() {
    selectedElement.value = 'select_element_placeholder';
  }

  Future<void> fetchGlobalTemplates() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('global_id_card_templates').get();
      globalTemplates.value = snap.docs.map((doc) => IdCardGlobalTemplateModel.fromMap({...doc.data(), 'id': doc.id})).toList();
    } catch (e) {
      debugPrint("Error fetching global templates: $e");
    }
  }

  Future<void> fetchClassroomsForPrint() async {
    try {
      if (availableClassroomsForPrint.isEmpty) {
        List<ClassroomModel> classrooms = await AcademyService.getClassroom();
        classrooms.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
        availableClassroomsForPrint.value = classrooms;
      }
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
    }
  }

  Future<void> fetchStaffForPrint(String roleType) async {
    isFetchingStaff.value = true;
    searchStaffQuery.value = '';
    availableStaffForPrint.clear();
    selectedStaffIdsToPrint.clear();

    try {
      List<UserModel> users = await UserService.getUserByType(roleType);
      users.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      availableStaffForPrint.value = users;
      selectedStaffIdsToPrint.value = users.map((u) => u.id ?? '').where((id) => id.isNotEmpty).toList();
    } catch (e) {
      debugPrint("Error fetching staff/teacher: $e");
    } finally {
      isFetchingStaff.value = false;
    }
  }

  void toggleClassroomSelection(String classId, bool isSelected) {
    if (isSelected) {
      selectedClassIdsToPrint.add(classId);
    } else {
      selectedClassIdsToPrint.remove(classId);
    }
    _fetchStudentsForSelectedClasses();
  }

  Future<void> _fetchStudentsForSelectedClasses() async {
    if (selectedClassIdsToPrint.isEmpty) {
      availableStudentsForPrint.clear();
      selectedStudentIdsToPrint.clear();
      searchStudentQuery.value = '';
      return;
    }

    isFetchingStudents.value = true;
    searchStudentQuery.value = '';
    try {
      List<StudentAdmissionModel> targetAdmissions = [];
      String? activeYear = setting.schoolSetting.value?.runningYear;
      Query query = dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active');
      if (activeYear != null) query = query.where('running_year', isEqualTo: activeYear);

      for (var i = 0; i < selectedClassIdsToPrint.length; i += 10) {
        final chunk = selectedClassIdsToPrint.skip(i).take(10).toList();
        final snap = await query.where('classroom_id', whereIn: chunk).get();
        targetAdmissions.addAll(snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList());
      }

      targetAdmissions.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      availableStudentsForPrint.value = targetAdmissions;
      selectedStudentIdsToPrint.value = targetAdmissions.map((e) => e.id!).where((id) => id.isNotEmpty).toList();
    } catch (e) {
      debugPrint("Error fetching students: $e");
    } finally {
      isFetchingStudents.value = false;
    }
  }

  Future<void> fetchIdCardTemplate() async {
    try {
      final doc = await dbRefs.settingRef.collection('settings').doc('id_card_template').get();
      if (doc.exists) {
        template.value = IdCardTemplateModel.fromMap(doc.data() as Map<String, dynamic>);
      } else {
        template.value = IdCardTemplateModel.defaultTemplate();
      }
    } catch (e) {
      debugPrint('Error fetching ID Card template: $e');
      template.value = IdCardTemplateModel.defaultTemplate();
    }
  }

  Future<void> saveSettingsOnly(BuildContext context) async {
    if (template.value == null) return;
    try {
      await dbRefs.settingRef.collection('settings').doc('id_card_template').set(template.value!.toMap());
      AppSnackbar.success(context, AppHelper.translate("design_settings_saved_successfully"));
    } catch (e) {
      AppSnackbar.error(context, "${AppHelper.translate("failed_to_save")}: $e");
    }
  }

  Future<void> saveTemplateAndPrintIdCards(BuildContext context) async {
    if (isPrinting.value || template.value == null) return;
    if (!printFront.value && !printBack.value) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("select_at_least_one_side_to_print"));
      return;
    }

    try {
      List<IdCardPrintItem> printItems = [];

      if (targetCategory.value == 'student') {
        if (selectedClassIdsToPrint.isEmpty) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate("select_at_least_one_class_to_print"));
          return;
        }

        List<StudentAdmissionModel> targetAdmissions = availableStudentsForPrint.where((s) => s.id != null && selectedStudentIdsToPrint.contains(s.id)).toList();

        if (targetAdmissions.isEmpty) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate("no_student_selected_for_print"));
          return;
        }

        List<String> userIds = targetAdmissions.map((e) => e.userId ?? '').where((id) => id.isNotEmpty).toSet().toList();
        List<UserModel> users = await UserService.getUserByListId(userIds);
        Map<String, UserModel> userMap = {for (var u in users) u.id!: u};

        for (var admission in targetAdmissions) {
          final u = userMap[admission.userId];
          printItems.add(
            IdCardPrintItem(
              id: admission.id ?? '',
              userId: admission.userId ?? admission.id ?? 'NO_ID',
              name: admission.name ?? u?.name ?? '-',
              idNumber: u?.regId ?? '-',
              subLabel: admission.className ?? '-',
              imageUrl: u?.image,
            ),
          );
        }
      } else {
        List<UserModel> targetStaff = availableStaffForPrint.where((u) => u.id != null && selectedStaffIdsToPrint.contains(u.id)).toList();

        if (targetStaff.isEmpty) {
          String roleLabel = targetCategory.value == 'teacher' ? AppHelper.translate("teacher") : AppHelper.translate("staff_tu");
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate("no_role_selected_for_print", args: [roleLabel]));
          return;
        }

        for (var u in targetStaff) {
          String fallbackRole = targetCategory.value == 'teacher' ? AppHelper.translate("teacher").toUpperCase() : AppHelper.translate("staff_tu").toUpperCase();
          printItems.add(
            IdCardPrintItem(
              id: u.id ?? '',
              userId: u.id ?? 'NO_ID',
              name: u.name ?? '-',
              idNumber: (u.regId ?? '-'),
              subLabel: (u.occupation != null && u.occupation!.isNotEmpty) ? u.occupation! : fallbackRole,
              imageUrl: u.image,
            ),
          );
        }
      }

      await dbRefs.settingRef.collection('settings').doc('id_card_template').set(template.value!.toMap());

      isPrinting.value = true;
      printProgress.value = 0;
      printTotal.value = printItems.length;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (ctx) => PopScope(
          canPop: false,
          child: AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            content: Padding(
              padding: const EdgeInsets.symmetric(vertical: 24.0, horizontal: 16.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const LoadingAnimationWidget(),
                  const SizedBox(height: 24),
                  Text(AppHelper.translate("preparing_pdf_document"), style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  const SizedBox(height: 8),
                  Obx(
                    () => Text(
                      AppHelper.translate("processing_cards_progress", args: [printProgress.value.toString(), printTotal.value.toString()]),
                      style: TextStyle(fontSize: 14, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      await _generateIdCardPdf(context, printItems, template.value!);

      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_print_card")}: $e');
        if (isPrinting.value) Navigator.of(context, rootNavigator: true).pop();
      }
    } finally {
      isPrinting.value = false;
    }
  }

  PdfColor _safePdfColor(String hexStr) {
    try {
      if (!hexStr.startsWith('#')) hexStr = '#$hexStr';
      return PdfColor.fromHex(hexStr);
    } catch (e) {
      return PdfColors.black;
    }
  }

  pw.Alignment _getPwAlignment(String align) {
    if (align == 'center') return pw.Alignment.center;
    if (align == 'right') return pw.Alignment.centerRight;
    return pw.Alignment.centerLeft;
  }

  pw.TextAlign _getTextAlign(String align) {
    if (align == 'center') return pw.TextAlign.center;
    if (align == 'right') return pw.TextAlign.right;
    return pw.TextAlign.left;
  }

  PdfPageFormat _getPaperFormat(String sizeName) {
    switch (sizeName) {
      case 'F4':
        return const PdfPageFormat(215.0 * PdfPageFormat.mm, 330.0 * PdfPageFormat.mm);
      case 'Legal':
        return PdfPageFormat.legal;
      case 'A4':
      default:
        return PdfPageFormat.a4;
    }
  }

  Future<void> _generateIdCardPdf(BuildContext context, List<IdCardPrintItem> items, IdCardTemplateModel templateData) async {
    final myFont = await PdfGoogleFonts.poppinsRegular();
    final myFontBold = await PdfGoogleFonts.poppinsBold();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: myFont,
        bold: myFontBold,
      ),
    );

    IdCardLayoutModel frontLayout = templateData.activeOrientation == 'vertical' ? templateData.verticalFront : templateData.horizontalFront;
    IdCardLayoutModel backLayout = templateData.activeOrientation == 'vertical' ? templateData.verticalBack : templateData.horizontalBack;

    final PdfPageFormat selectedPaperFormat = _getPaperFormat(templateData.paperSize);

    pw.ImageProvider? fBg;
    pw.ImageProvider? bBg;
    if (frontLayout.backgroundUrl.isNotEmpty) {
      try {
        fBg = await networkImage(frontLayout.backgroundUrl);
      } catch (_) {}
    }
    if (backLayout.backgroundUrl.isNotEmpty) {
      try {
        bBg = await networkImage(backLayout.backgroundUrl);
      } catch (_) {}
    }

    String schoolName = setting.schoolSetting.value?.name ?? AppHelper.translate("school_name_placeholder");
    pw.ImageProvider? sLogo;
    if (setting.schoolSetting.value?.logo != null && setting.schoolSetting.value!.logo!.isNotEmpty) {
      try {
        sLogo = await networkImage(setting.schoolSetting.value!.logo!);
      } catch (_) {}
    }

    Map<String, pw.ImageProvider> customImgs = {};
    for (var img in [...frontLayout.customImages, ...backLayout.customImages]) {
      if (img.imageUrl.isNotEmpty && !customImgs.containsKey(img.imageUrl)) {
        try {
          customImgs[img.imageUrl] = await networkImage(img.imageUrl);
        } catch (_) {}
      }
    }

    int cardsPerPage = 8;
    if (templateData.activeOrientation == 'horizontal') {
      cardsPerPage = (templateData.paperSize == 'F4' || templateData.paperSize == 'Legal') ? 10 : 8;
    } else {
      cardsPerPage = 9;
    }

    for (var i = 0; i < items.length; i += cardsPerPage) {
      final chunk = items.skip(i).take(cardsPerPage).toList();
      List<pw.Widget> fCards = [];
      List<pw.Widget> bCards = [];

      for (var item in chunk) {
        printProgress.value += 1;
        if (printProgress.value % 5 == 0) await Future.delayed(const Duration(milliseconds: 5));

        pw.ImageProvider? avatar;
        if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
          try {
            avatar = await networkImage(item.imageUrl!);
          } catch (_) {}
        }

        if (printFront.value) fCards.add(_buildDynamicIdCardPdf(item, avatar, frontLayout, templateData.activeOrientation, fBg, schoolName, sLogo, customImgs));
        if (printBack.value) bCards.add(_buildDynamicIdCardPdf(item, avatar, backLayout, templateData.activeOrientation, bBg, schoolName, sLogo, customImgs));
      }

      if (printFront.value) {
        doc.addPage(
          pw.Page(
            pageFormat: selectedPaperFormat,
            margin: const pw.EdgeInsets.all(16),
            build: (ctx) => pw.Wrap(spacing: 16, runSpacing: 16, children: fCards),
          ),
        );
      }
      if (printBack.value) {
        doc.addPage(
          pw.Page(
            pageFormat: selectedPaperFormat,
            margin: const pw.EdgeInsets.all(16),
            build: (ctx) => pw.Wrap(spacing: 16, runSpacing: 16, children: bCards),
          ),
        );
      }
    }

    await Printing.layoutPdf(format: selectedPaperFormat, onLayout: (PdfPageFormat format) async => doc.save(), name: 'ID_Cards_${targetCategory.value.toUpperCase()}');
  }

  pw.Widget _buildDynamicIdCardPdf(IdCardPrintItem item, pw.ImageProvider? avatar, IdCardLayoutModel layout, String orientation, pw.ImageProvider? bg, String instName, pw.ImageProvider? instLogo, Map<String, pw.ImageProvider> cImgs) {
    bool isVert = orientation == 'vertical';
    double cW = isVert ? 153 : 244;
    double cH = isVert ? 244 : 153;
    List<Map<String, dynamic>> layers = [];

    void addT(IdCardElement el, String txt) {
      if (!el.isVisible) return;
      pw.Widget w = pw.Container(
        width: el.w,
        alignment: _getPwAlignment(el.textAlign),
        child: pw.Text(
          txt,
          textAlign: _getTextAlign(el.textAlign),
          style: pw.TextStyle(fontSize: el.fontSize, color: _safePdfColor(el.colorHex), fontWeight: el.isBold ? pw.FontWeight.bold : pw.FontWeight.normal, fontStyle: el.isItalic ? pw.FontStyle.italic : pw.FontStyle.normal),
        ),
      );
      if (el.rotation != 0) w = pw.Transform.rotateBox(angle: el.rotation * math.pi / 180, child: w);
      layers.add({'z': el.zIndex, 'w': pw.Positioned(left: el.x, top: el.y, child: w)});
    }

    void addImageNode(IdCardElement el, pw.ImageProvider? img, {pw.BoxFit fit = pw.BoxFit.fill, bool isPhoto = false, bool isLogo = false}) {
      if (!el.isVisible) return;
      if (!isPhoto && !isLogo && img == null) return;

      pw.Widget w = pw.Container(
        width: el.w,
        height: el.h,
        decoration: pw.BoxDecoration(
          color: (isPhoto || isLogo) && img == null ? PdfColor.fromHex('#E0E0E0') : null,
          border: el.borderWidth > 0 ? pw.Border.all(color: _safePdfColor(el.borderColorHex), width: el.borderWidth) : null,
          borderRadius: pw.BorderRadius.circular(el.borderRadius),
        ),
        child: pw.ClipRRect(
          horizontalRadius: el.borderRadius,
          verticalRadius: el.borderRadius,
          child: img != null
              ? pw.Image(img, fit: fit)
              : ((isPhoto || isLogo)
                    ? pw.Center(
                        child: pw.Text(isPhoto ? AppHelper.translate("photo") : AppHelper.translate("logo_label"), style: const pw.TextStyle(fontSize: 6, color: PdfColors.white)),
                      )
                    : pw.SizedBox()),
        ),
      );

      if (el.rotation != 0) w = pw.Transform.rotateBox(angle: el.rotation * math.pi / 180, child: w);
      layers.add({'z': el.zIndex, 'w': pw.Positioned(left: el.x, top: el.y, child: w)});
    }

    addImageNode(layout.schoolLogo, instLogo, fit: pw.BoxFit.contain, isLogo: true);
    addImageNode(layout.photo, avatar, fit: pw.BoxFit.cover, isPhoto: true);

    if (layout.qrCode.isVisible) {
      pw.Widget q = pw.Container(
        width: layout.qrCode.w,
        height: layout.qrCode.h,
        child: pw.BarcodeWidget(barcode: pw.Barcode.qrCode(), data: item.userId, drawText: false, color: _safePdfColor(layout.qrCode.colorHex)),
      );
      if (layout.qrCode.rotation != 0) q = pw.Transform.rotateBox(angle: layout.qrCode.rotation * math.pi / 180, child: q);
      layers.add({'z': layout.qrCode.zIndex, 'w': pw.Positioned(left: layout.qrCode.x, top: layout.qrCode.y, child: q)});
    }

    addT(layout.schoolName, instName.toUpperCase());
    addT(layout.name, item.name.toUpperCase());
    addT(layout.nisn, item.idNumber);
    addT(layout.className, item.subLabel);
    for (var l in layout.customLabels) addT(l, l.label);

    for (var img in layout.customImages) {
      if (cImgs.containsKey(img.imageUrl)) {
        addImageNode(img, cImgs[img.imageUrl], fit: pw.BoxFit.fill);
      }
    }

    layers.sort((a, b) => (a['z'] as int).compareTo(b['z'] as int));

    return pw.Container(
      width: cW,
      height: cH,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: PdfColors.grey400, width: 0.5),
        color: PdfColors.white,
      ),
      child: pw.Stack(
        children: [
          if (bg != null) pw.Positioned.fill(child: pw.Image(bg, fit: pw.BoxFit.fill)),
          ...layers.map((e) => e['w'] as pw.Widget),
        ],
      ),
    );
  }
}
