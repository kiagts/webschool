import 'dart:math' as math;
import 'dart:typed_data';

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

  // Active sidebar tab: 0 = Data & Cetak, 1 = Desain & Elemen
  final activeEditorTab = 0.obs;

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

  // Print side & page alignment options
  final printFront = true.obs;
  final printBack = true.obs;
  final frontPrintAlign = 'left'.obs; // 'left' | 'center' | 'right'
  final backPrintAlign = 'right'.obs; // 'left' | 'center' | 'right' (default right for duplex matching)
  final mirrorBackRowOrder = true.obs; // Reverse row card order on back page so duplex front/back match

  final isPrinting = false.obs;
  final isSaving = false.obs;
  final isUploadingBg = false.obs;
  final printProgress = 0.obs;
  final printTotal = 0.obs;

  final availableClassroomsForPrint = <ClassroomModel>[].obs;
  final globalTemplates = <IdCardGlobalTemplateModel>[].obs;

  late PageController pageController;

  // Concurrency & anti-double-execution guards
  bool _isFetchingTemplate = false;
  bool _isFetchingClassrooms = false;
  int _studentFetchToken = 0;
  int _staffFetchToken = 0;
  DateTime? _lastPrintTriggerTime;
  DateTime? _lastSaveTriggerTime;

  List<StudentAdmissionModel> get filteredStudentsForPrint {
    if (searchStudentQuery.value.isEmpty) {
      return availableStudentsForPrint;
    }
    final q = searchStudentQuery.value.toLowerCase();
    return availableStudentsForPrint.where((student) {
      return (student.name ?? '').toLowerCase().contains(q);
    }).toList();
  }

  List<UserModel> get filteredStaffForPrint {
    if (searchStaffQuery.value.isEmpty) {
      return availableStaffForPrint;
    }
    final q = searchStaffQuery.value.toLowerCase();
    return availableStaffForPrint.where((u) {
      final matchName = (u.name ?? '').toLowerCase().contains(q);
      final matchId = (u.regId ?? '').toLowerCase().contains(q);
      return matchName || matchId;
    }).toList();
  }

  int get activeSelectedCount {
    if (targetCategory.value == 'student') {
      return selectedStudentIdsToPrint.length;
    }
    return selectedStaffIdsToPrint.length;
  }

  @override
  void onInit() {
    super.onInit();
    pageController = PageController(initialPage: 0);
    fetchGlobalTemplates();
    fetchIdCardTemplate();
    fetchClassroomsForPrint();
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
    final newSide = pageIndex == 0 ? 'front' : 'back';
    if (activeSide.value == newSide) return;
    activeSide.value = newSide;
    _resetSelectedElementIfOutOfBounds();
    refreshTemplate();
  }

  void selectElementOnCanvas(String elementKey) {
    selectedElement.value = elementKey;
    if (elementKey != 'select_element_placeholder') {
      activeEditorTab.value = 1; // Auto-focus design tab when element is clicked
    }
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
    if (_isFetchingClassrooms || availableClassroomsForPrint.isNotEmpty) return;
    _isFetchingClassrooms = true;
    try {
      List<ClassroomModel> classrooms = await AcademyService.getClassroom();
      final Map<String, ClassroomModel> uniqueMap = {};
      for (final c in classrooms) {
        if (c.id != null && c.id!.isNotEmpty) {
          uniqueMap[c.id!] = c;
        }
      }
      final deduplicated = uniqueMap.values.toList()
        ..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      availableClassroomsForPrint.value = deduplicated;
    } catch (e) {
      debugPrint("Error fetching classrooms: $e");
    } finally {
      _isFetchingClassrooms = false;
    }
  }

  Future<void> fetchStaffForPrint(String roleType) async {
    final int currentToken = ++_staffFetchToken;
    isFetchingStaff.value = true;
    searchStaffQuery.value = '';
    availableStaffForPrint.clear();
    selectedStaffIdsToPrint.clear();

    try {
      List<UserModel> users = await UserService.getUserByType(roleType);
      if (currentToken != _staffFetchToken) return;

      final Map<String, UserModel> uniqueUsers = {};
      for (final u in users) {
        if (u.id != null && u.id!.isNotEmpty) {
          uniqueUsers[u.id!] = u;
        }
      }
      final sortedUsers = uniqueUsers.values.toList()
        ..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      availableStaffForPrint.value = sortedUsers;
      selectedStaffIdsToPrint.value = sortedUsers.map((u) => u.id!).toList();
    } catch (e) {
      debugPrint("Error fetching staff/teacher: $e");
    } finally {
      if (currentToken == _staffFetchToken) {
        isFetchingStaff.value = false;
      }
    }
  }

  void toggleClassroomSelection(String classId, bool isSelected) {
    if (classId.isEmpty) return;
    bool changed = false;

    if (isSelected) {
      if (!selectedClassIdsToPrint.contains(classId)) {
        selectedClassIdsToPrint.add(classId);
        changed = true;
      }
    } else {
      if (selectedClassIdsToPrint.contains(classId)) {
        selectedClassIdsToPrint.remove(classId);
        changed = true;
      }
    }

    if (changed) {
      _fetchStudentsForSelectedClasses();
    }
  }

  void selectAllClassrooms() {
    final allIds = availableClassroomsForPrint
        .map((c) => c.id ?? '')
        .where((id) => id.isNotEmpty)
        .toSet()
        .toList();
    if (selectedClassIdsToPrint.length == allIds.length &&
        selectedClassIdsToPrint.toSet().containsAll(allIds)) {
      return;
    }
    selectedClassIdsToPrint.value = allIds;
    _fetchStudentsForSelectedClasses();
  }

  void clearClassroomSelection() {
    if (selectedClassIdsToPrint.isEmpty) return;
    selectedClassIdsToPrint.clear();
    _studentFetchToken++;
    isFetchingStudents.value = false;
    availableStudentsForPrint.clear();
    selectedStudentIdsToPrint.clear();
    searchStudentQuery.value = '';
  }

  Future<void> _fetchStudentsForSelectedClasses() async {
    final int currentToken = ++_studentFetchToken;

    if (selectedClassIdsToPrint.isEmpty) {
      isFetchingStudents.value = false;
      availableStudentsForPrint.clear();
      selectedStudentIdsToPrint.clear();
      searchStudentQuery.value = '';
      return;
    }

    isFetchingStudents.value = true;
    searchStudentQuery.value = '';

    // Debounce rapid multi-class clicks so Firestore only executes once for the final selection
    await Future.delayed(const Duration(milliseconds: 90));
    if (currentToken != _studentFetchToken) return;

    try {
      final List<String> uniqueClassIds = selectedClassIdsToPrint.toSet().toList();
      final Map<String, StudentAdmissionModel> uniqueAdmissions = {};

      String? activeYear = setting.schoolSetting.value?.runningYear;
      Query query = dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active');
      if (activeYear != null) query = query.where('running_year', isEqualTo: activeYear);

      for (var i = 0; i < uniqueClassIds.length; i += 10) {
        final chunk = uniqueClassIds.skip(i).take(10).toList();
        final snap = await query.where('classroom_id', whereIn: chunk).get();
        if (currentToken != _studentFetchToken) return;

        for (var doc in snap.docs) {
          final model = StudentAdmissionModel.fromFirestore(doc);
          final key = (model.id != null && model.id!.isNotEmpty) ? model.id! : doc.id;
          uniqueAdmissions[key] = model;
        }
      }

      if (currentToken != _studentFetchToken) return;

      final List<StudentAdmissionModel> targetAdmissions = uniqueAdmissions.values.toList()
        ..sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      availableStudentsForPrint.value = targetAdmissions;
      selectedStudentIdsToPrint.value = targetAdmissions
          .map((e) => e.id ?? '')
          .where((id) => id.isNotEmpty)
          .toSet()
          .toList();
    } catch (e) {
      debugPrint("Error fetching students: $e");
    } finally {
      if (currentToken == _studentFetchToken) {
        isFetchingStudents.value = false;
      }
    }
  }

  Future<void> fetchIdCardTemplate() async {
    if (_isFetchingTemplate || template.value != null) return;
    _isFetchingTemplate = true;
    try {
      final doc = await dbRefs.settingRef.collection('settings').doc('id_card_template').get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        template.value = IdCardTemplateModel.fromMap(data);
        if (data['front_print_align'] is String) {
          frontPrintAlign.value = data['front_print_align'];
        }
        if (data['back_print_align'] is String) {
          backPrintAlign.value = data['back_print_align'];
        }
        if (data['mirror_back_row_order'] is bool) {
          mirrorBackRowOrder.value = data['mirror_back_row_order'];
        }
      } else {
        template.value = IdCardTemplateModel.defaultTemplate();
      }
    } catch (e) {
      debugPrint('Error fetching ID Card template: $e');
      template.value = IdCardTemplateModel.defaultTemplate();
    } finally {
      _isFetchingTemplate = false;
    }
  }

  Map<String, dynamic> _serializeTemplateWithPrintAlign() {
    return {
      ...template.value!.toMap(),
      'front_print_align': frontPrintAlign.value,
      'back_print_align': backPrintAlign.value,
      'mirror_back_row_order': mirrorBackRowOrder.value,
    };
  }

  Future<void> saveSettingsOnly(BuildContext context) async {
    if (template.value == null || isSaving.value || isPrinting.value) return;
    final now = DateTime.now();
    if (_lastSaveTriggerTime != null && now.difference(_lastSaveTriggerTime!).inMilliseconds < 800) {
      return;
    }
    _lastSaveTriggerTime = now;

    isSaving.value = true;
    try {
      await dbRefs.settingRef.collection('settings').doc('id_card_template').set(_serializeTemplateWithPrintAlign());
      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("design_settings_saved_successfully"));
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, "${AppHelper.translate("failed_to_save")}: $e");
      }
    } finally {
      isSaving.value = false;
    }
  }

  Future<void> saveTemplateAndPrintIdCards(BuildContext context) async {
    // Immediate synchronous guard against double-taps & parallel execution
    if (isPrinting.value || isSaving.value || template.value == null) return;
    final now = DateTime.now();
    if (_lastPrintTriggerTime != null && now.difference(_lastPrintTriggerTime!).inMilliseconds < 1000) {
      return;
    }
    _lastPrintTriggerTime = now;

    if (!printFront.value && !printBack.value) {
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("select_at_least_one_side_to_print"));
      return;
    }

    if (targetCategory.value == 'student') {
      if (isFetchingStudents.value) return;
      if (selectedClassIdsToPrint.isEmpty) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate("select_at_least_one_class_to_print"));
        return;
      }
      if (selectedStudentIdsToPrint.isEmpty) {
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate("no_student_selected_for_print"));
        return;
      }
    } else {
      if (isFetchingStaff.value) return;
      if (selectedStaffIdsToPrint.isEmpty) {
        String roleLabel = targetCategory.value == 'teacher' ? AppHelper.translate("teacher") : AppHelper.translate("staff_tu");
        if (context.mounted) AppSnackbar.error(context, AppHelper.translate("no_role_selected_for_print", args: [roleLabel]));
        return;
      }
    }

    // Lock printing state BEFORE any async await so a second click can never slip through
    isPrinting.value = true;
    printProgress.value = 0;
    printTotal.value = 0;
    bool isDialogOpen = false;

    try {
      final List<IdCardPrintItem> printItems = [];
      final Set<String> seenItemIds = {};

      if (targetCategory.value == 'student') {
        final selectedSet = selectedStudentIdsToPrint.toSet();
        final List<StudentAdmissionModel> targetAdmissions = [];
        for (final s in availableStudentsForPrint) {
          if (s.id != null && selectedSet.contains(s.id) && seenItemIds.add(s.id!)) {
            targetAdmissions.add(s);
          }
        }

        if (targetAdmissions.isEmpty) {
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate("no_student_selected_for_print"));
          return;
        }

        final List<String> userIds = targetAdmissions
            .map((e) => e.userId ?? '')
            .where((id) => id.isNotEmpty)
            .toSet()
            .toList();
        final List<UserModel> users = userIds.isNotEmpty ? await UserService.getUserByListId(userIds) : [];
        final Map<String, UserModel> userMap = {
          for (var u in users)
            if (u.id != null) u.id!: u
        };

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
        final selectedSet = selectedStaffIdsToPrint.toSet();
        final List<UserModel> targetStaff = [];
        for (final u in availableStaffForPrint) {
          if (u.id != null && selectedSet.contains(u.id) && seenItemIds.add(u.id!)) {
            targetStaff.add(u);
          }
        }

        if (targetStaff.isEmpty) {
          String roleLabel = targetCategory.value == 'teacher' ? AppHelper.translate("teacher") : AppHelper.translate("staff_tu");
          if (context.mounted) AppSnackbar.error(context, AppHelper.translate("no_role_selected_for_print", args: [roleLabel]));
          return;
        }

        for (var u in targetStaff) {
          String fallbackRole = targetCategory.value == 'teacher'
              ? AppHelper.translate("teacher").toUpperCase()
              : AppHelper.translate("staff_tu").toUpperCase();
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

      printTotal.value = printItems.length;

      if (context.mounted) {
        isDialogOpen = true;
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => PopScope(
            canPop: false,
            child: AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              content: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20.0, horizontal: 12.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LoadingAnimationWidget(),
                    const SizedBox(height: 20),
                    Text(
                      AppHelper.translate("preparing_pdf_document"),
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                    ),
                    const SizedBox(height: 6),
                    Obx(
                          () => Text(
                        AppHelper.translate("processing_cards_progress", args: [printProgress.value.toString(), printTotal.value.toString()]),
                        style: TextStyle(fontSize: 13, color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      await dbRefs.settingRef.collection('settings').doc('id_card_template').set(_serializeTemplateWithPrintAlign());

      final PdfPageFormat selectedPaperFormat = _getPaperFormat(template.value!.paperSize);
      final Uint8List pdfBytes = await _buildIdCardPdfBytes(printItems, template.value!, selectedPaperFormat);

      // Dismiss progress dialog BEFORE opening native/OS print preview so routes never collide
      if (isDialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        isDialogOpen = false;
      }

      await Printing.layoutPdf(
        format: selectedPaperFormat,
        onLayout: (PdfPageFormat format) async => pdfBytes,
        name: 'ID_Cards_${targetCategory.value.toUpperCase()}',
      );
    } catch (e) {
      if (isDialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        isDialogOpen = false;
      }
      if (context.mounted) {
        AppSnackbar.error(context, '${AppHelper.translate("failed_to_print_card")}: $e');
      }
    } finally {
      if (isDialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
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

  pw.Alignment _getPageTopAlignment(String align) {
    if (align == 'center') return pw.Alignment.topCenter;
    if (align == 'right') return pw.Alignment.topRight;
    return pw.Alignment.topLeft;
  }

  pw.WrapAlignment _getWrapAlignment(String align) {
    if (align == 'center') return pw.WrapAlignment.center;
    if (align == 'right') return pw.WrapAlignment.end;
    return pw.WrapAlignment.start;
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

  Future<Uint8List> _buildIdCardPdfBytes(
      List<IdCardPrintItem> items,
      IdCardTemplateModel templateData,
      PdfPageFormat selectedPaperFormat,
      ) async {
    final myFont = await PdfGoogleFonts.poppinsRegular();
    final myFontBold = await PdfGoogleFonts.poppinsBold();

    final doc = pw.Document(
      theme: pw.ThemeData.withFont(
        base: myFont,
        bold: myFontBold,
      ),
    );

    final bool isVert = templateData.activeOrientation == 'vertical';
    final IdCardLayoutModel frontLayout = isVert ? templateData.verticalFront : templateData.horizontalFront;
    final IdCardLayoutModel backLayout = isVert ? templateData.verticalBack : templateData.horizontalBack;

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

    final Map<String, pw.ImageProvider> customImgs = {};
    for (var img in [...frontLayout.customImages, ...backLayout.customImages]) {
      if (img.imageUrl.isNotEmpty && !customImgs.containsKey(img.imageUrl)) {
        try {
          customImgs[img.imageUrl] = await networkImage(img.imageUrl);
        } catch (_) {}
      }
    }

    final int cardsPerPage = isVert
        ? 9
        : ((templateData.paperSize == 'F4' || templateData.paperSize == 'Legal') ? 10 : 8);
    final int colsPerRow = isVert ? 3 : 2;

    for (var i = 0; i < items.length; i += cardsPerPage) {
      final chunk = items.skip(i).take(cardsPerPage).toList();
      final List<pw.Widget> fCards = [];
      final List<pw.Widget> bCards = [];

      for (var item in chunk) {
        printProgress.value += 1;
        if (printProgress.value % 5 == 0) await Future.delayed(const Duration(milliseconds: 5));

        pw.ImageProvider? avatar;
        if (item.imageUrl != null && item.imageUrl!.isNotEmpty) {
          try {
            avatar = await networkImage(item.imageUrl!);
          } catch (_) {}
        }

        if (printFront.value) {
          fCards.add(_buildDynamicIdCardPdf(item, avatar, frontLayout, templateData.activeOrientation, fBg, schoolName, sLogo, customImgs));
        }
        if (printBack.value) {
          bCards.add(_buildDynamicIdCardPdf(item, avatar, backLayout, templateData.activeOrientation, bBg, schoolName, sLogo, customImgs));
        }
      }

      if (printFront.value) {
        final String fAlign = frontPrintAlign.value;
        doc.addPage(
          pw.Page(
            pageFormat: selectedPaperFormat,
            margin: const pw.EdgeInsets.all(16),
            build: (ctx) => pw.Container(
              width: double.infinity,
              alignment: _getPageTopAlignment(fAlign),
              child: pw.Wrap(
                alignment: _getWrapAlignment(fAlign),
                crossAxisAlignment: pw.WrapCrossAlignment.start,
                spacing: 16,
                runSpacing: 16,
                children: fCards,
              ),
            ),
          ),
        );
      }

      if (printBack.value) {
        final String bAlign = backPrintAlign.value;
        List<pw.Widget> orderedBackCards = bCards;

        // If duplex mirroring is active, reverse each row so Card 1 on Front-Left matches Card 1 on Back-Right when paper is flipped
        if (printFront.value && mirrorBackRowOrder.value && bCards.length > 1) {
          orderedBackCards = [];
          for (int r = 0; r < bCards.length; r += colsPerRow) {
            final rowSlice = bCards.skip(r).take(colsPerRow).toList();
            orderedBackCards.addAll(rowSlice.reversed);
          }
        }

        doc.addPage(
          pw.Page(
            pageFormat: selectedPaperFormat,
            margin: const pw.EdgeInsets.all(16),
            build: (ctx) => pw.Container(
              width: double.infinity,
              alignment: _getPageTopAlignment(bAlign),
              child: pw.Wrap(
                alignment: _getWrapAlignment(bAlign),
                crossAxisAlignment: pw.WrapCrossAlignment.start,
                spacing: 16,
                runSpacing: 16,
                children: orderedBackCards,
              ),
            ),
          ),
        );
      }
    }

    return doc.save();
  }

  pw.Widget _buildDynamicIdCardPdf(
      IdCardPrintItem item,
      pw.ImageProvider? avatar,
      IdCardLayoutModel layout,
      String orientation,
      pw.ImageProvider? bg,
      String instName,
      pw.ImageProvider? instLogo,
      Map<String, pw.ImageProvider> cImgs,
      ) {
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
          style: pw.TextStyle(
            fontSize: el.fontSize,
            color: _safePdfColor(el.colorHex),
            fontWeight: el.isBold ? pw.FontWeight.bold : pw.FontWeight.normal,
            fontStyle: el.isItalic ? pw.FontStyle.italic : pw.FontStyle.normal,
          ),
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
            child: pw.Text(
              isPhoto ? AppHelper.translate("photo") : AppHelper.translate("logo_label"),
              style: const pw.TextStyle(fontSize: 6, color: PdfColors.white),
            ),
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
        child: pw.BarcodeWidget(
          barcode: pw.Barcode.qrCode(),
          data: item.userId,
          drawText: false,
          color: _safePdfColor(layout.qrCode.colorHex),
        ),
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
      color: PdfColors.white,
      child: pw.Stack(
        children: [
          if (bg != null) pw.Positioned.fill(child: pw.Image(bg, fit: pw.BoxFit.fill)),
          ...layers.map((e) => e['w'] as pw.Widget),
        ],
      ),
    );
  }
}