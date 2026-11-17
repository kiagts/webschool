import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:file_saver/file_saver.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/setting/id_card_global_template_model.dart';
import 'package:skulhub/models/setting/id_card_template_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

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

/// Representasi gambar yang telah di-decode menjadi XObject PDF 1.4
/// lengkap dengan dimensi asli (`width`, `height`) untuk perhitungan `BoxFit.cover`/`BoxFit.contain`
/// serta `/SMask` (8-bit Alpha Channel) agar gambar PNG tampil 100% transparan.
class _PdfDecodedImageXObject {
  final String xObjectName;
  final int width;
  final int height;
  final String filterName; // '/ASCIIHexDecode'
  final String asciiStreamData;
  final String? alphaHexStreamData; // Soft-Mask untuk PNG transparan

  const _PdfDecodedImageXObject({
    required this.xObjectName,
    required this.width,
    required this.height,
    required this.filterName,
    required this.asciiStreamData,
    this.alphaHexStreamData,
  });
}

class StudentIdCardPrintController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find();

  /// GlobalKey untuk kanvas kartu (mendukung mode 1 sisi maupun berdampingan depan-belakang)
  final GlobalKey cardCanvasGlobalKey = GlobalKey();
  final GlobalKey cardFrontCanvasGlobalKey = GlobalKey();
  final GlobalKey cardBackCanvasGlobalKey = GlobalKey();

  /// Helper terjemahan aman: memanggil `AppHelper.translate(key)` terlebih dahulu,
  /// namun jika key belum terdaftar di file JSON lokal (mengembalikan nama key mentah),
  /// otomatis menampilkan teks fallback yang ramah pengguna.
  static String tr(String key, String fallback) {
    final res = AppHelper.translate(key).trim();
    if (res.isEmpty || res == key) {
      return fallback;
    }
    return res;
  }

  // --- MULTI-TEMPLATE LIBRARY STATE (MENDUKUNG UNLIMITED TEMPLATE + AUTO-MIGRASI LAMA) ---
  final schoolTemplates = <IdCardTemplateModel>[].obs;
  final activeTemplateId = ''.obs;
  final selectedCategoryFilter = 'all'.obs;

  final template = Rxn<IdCardTemplateModel>();
  final activeSide = 'front'.obs;

  /// Jika true, kanvas pratinjau menampilkan Sisi Depan & Sisi Belakang secara berdampingan (Side-by-Side)
  final previewSideBySide = true.obs;

  // State internal identifier for element selection
  final selectedElement = 'select_element_placeholder'.obs;

  // Active sidebar tab: 0 = Data & Cetak, 1 = Desain & Layer
  final activeEditorTab = 0.obs;

  final targetCategory = 'student'.obs;

  // --- UNDO & REDO HISTORY STACK ---
  static const int _maxHistorySteps = 45;
  final List<Map<String, dynamic>> _undoStack = [];
  final List<Map<String, dynamic>> _redoStack = [];
  final canUndo = false.obs;
  final canRedo = false.obs;
  String? _lastRecordedStateSignature;

  // --- DRAG & DROP CANVAS GUIDES & SNAP STATE ---
  final snapToCenterEnabled = true.obs;
  final showCanvasGrid = true.obs;
  final isSnappedVerticalCenter = false.obs;
  final isSnappedHorizontalCenter = false.obs;

  // --- LIVE PREVIEW ITEM INDEX & USER CACHE (AGAR PREVIEW 100% SAMA DENGAN PDF) ---
  final previewItemIndex = 0.obs;
  final studentUserMap = <String, UserModel>{}.obs;

  final selectedClassIdsToPrint = <String>[].obs;
  final availableStudentsForPrint = <StudentAdmissionModel>[].obs;
  final selectedStudentIdsToPrint = <String>[].obs;
  final isFetchingStudents = false.obs;
  final searchStudentQuery = ''.obs;

  final availableStaffForPrint = <UserModel>[].obs;
  final selectedStaffIdsToPrint = <String>[].obs;
  final isFetchingStaff = false.obs;
  final searchStaffQuery = ''.obs;

  // Print side, PVC fold layout mode & page alignment options
  final printFront = true.obs;
  final printBack = true.obs;

  /// Mode cetak berdampingan (Sisi Belakang tepat di samping Sisi Depan untuk PVC lipat):
  /// - `true`: Depan & Belakang berdampingan dalam 1 halaman (PVC Lipat)
  /// - `false`: Halaman Depan & Halaman Belakang terpisah (Bolak-Balik / Duplex)
  final printSideBySideFold = true.obs;

  /// Jarak spasi tengah (pt) antara kartu Depan & Belakang saat mode lipat PVC (default 5.0)
  final foldGap = 5.0.obs;

  /// Rotasi otomatis pasangan kartu Vertikal menjadi posisi vertikal (2 kolom/baris) saat cetak agar tidak boros kertas
  final rotateVerticalFoldOnPrint = true.obs;

  final frontPrintAlign = 'center'.obs; // 'left' | 'center' | 'right'
  final backPrintAlign = 'right'.obs; // 'left' | 'center' | 'right'
  final mirrorBackRowOrder = true.obs;

  final isPrinting = false.obs;
  final isSaving = false.obs;
  final isUploadingBg = false.obs;
  final printProgress = 0.obs;
  final printTotal = 0.obs;

  final availableClassroomsForPrint = <ClassroomModel>[].obs;
  final globalTemplates = <IdCardGlobalTemplateModel>[].obs;

  late PageController pageController;

  // Persistent TextEditingControllers untuk mencegah pembuatan ulang TextField & flicker saat mengetik
  final TextEditingController bgUrlTextController = TextEditingController();
  final TextEditingController elementTitleTextController = TextEditingController();
  final TextEditingController customLabelTextController = TextEditingController();
  final TextEditingController codeDataTextController = TextEditingController();
  final Map<String, TextEditingController> _colorControllers = {};

  // Concurrency & anti-double-execution guards
  bool _isFetchingTemplate = false;
  bool _isFetchingClassrooms = false;
  int _studentFetchToken = 0;
  int _staffFetchToken = 0;
  DateTime? _lastPrintTriggerTime;
  DateTime? _lastSaveTriggerTime;

  static String? normalizeValidImageUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty || trimmed == 'null') return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    return null;
  }

  TextEditingController colorTextControllerFor(String key, String currentValue) {
    final ctrl = _colorControllers.putIfAbsent(
      key,
      () => TextEditingController(text: currentValue),
    );
    if (ctrl.text != currentValue) {
      ctrl.value = ctrl.value.copyWith(
        text: currentValue,
        selection: TextSelection.collapsed(offset: currentValue.length),
        composing: TextRange.empty,
      );
    }
    return ctrl;
  }

  void syncEditorTextControllers() {
    final layout = activeLayout;
    if (bgUrlTextController.text != layout.backgroundUrl) {
      bgUrlTextController.value = bgUrlTextController.value.copyWith(
        text: layout.backgroundUrl,
        selection: TextSelection.collapsed(offset: layout.backgroundUrl.length),
        composing: TextRange.empty,
      );
    }

    final el = getElementByKey(selectedElement.value);
    if (el != null) {
      if (elementTitleTextController.text != el.elementTitle) {
        elementTitleTextController.value = elementTitleTextController.value.copyWith(
          text: el.elementTitle,
          selection: TextSelection.collapsed(offset: el.elementTitle.length),
          composing: TextRange.empty,
        );
      }
      if (customLabelTextController.text != el.label) {
        customLabelTextController.value = customLabelTextController.value.copyWith(
          text: el.label,
          selection: TextSelection.collapsed(offset: el.label.length),
          composing: TextRange.empty,
        );
      }
      final String activeCodeData = el.codeData.trim().isNotEmpty ? el.codeData : '{user_id}';
      if (codeDataTextController.text != activeCodeData) {
        codeDataTextController.value = codeDataTextController.value.copyWith(
          text: activeCodeData,
          selection: TextSelection.collapsed(offset: activeCodeData.length),
          composing: TextRange.empty,
        );
      }
    }
  }

  // ===========================================================================
  // UNDO & REDO ENGINE (BEBAS FLICKER)
  // ===========================================================================

  Map<String, dynamic>? _captureCurrentSnapshot() {
    if (template.value == null) return null;
    return {
      'template': jsonDecode(jsonEncode(template.value!.toMap())),
      'activeSide': activeSide.value,
      'selectedElement': selectedElement.value,
    };
  }

  void _updateUndoRedoFlags() {
    final bool hasU = _undoStack.isNotEmpty;
    final bool hasR = _redoStack.isNotEmpty;
    if (canUndo.value != hasU) canUndo.value = hasU;
    if (canRedo.value != hasR) canRedo.value = hasR;
  }

  void clearUndoHistory() {
    _undoStack.clear();
    _redoStack.clear();
    _lastRecordedStateSignature = null;
    _updateUndoRedoFlags();
  }

  void recordUndoSnapshot() {
    final snap = _captureCurrentSnapshot();
    if (snap == null) return;
    final sig = jsonEncode(snap['template']);
    if (_lastRecordedStateSignature == sig && _undoStack.isNotEmpty) {
      return;
    }
    _lastRecordedStateSignature = sig;
    _undoStack.add(snap);
    if (_undoStack.length > _maxHistorySteps) {
      _undoStack.removeAt(0);
    }
    _redoStack.clear();
    _updateUndoRedoFlags();
  }

  void undo() {
    if (_undoStack.isEmpty || template.value == null) return;
    final currentSnap = _captureCurrentSnapshot();
    if (currentSnap != null) {
      _redoStack.add(currentSnap);
    }
    final prevSnap = _undoStack.removeLast();
    _restoreSnapshot(prevSnap);
    _updateUndoRedoFlags();
  }

  void redo() {
    if (_redoStack.isEmpty || template.value == null) return;
    final currentSnap = _captureCurrentSnapshot();
    if (currentSnap != null) {
      _undoStack.add(currentSnap);
    }
    final nextSnap = _redoStack.removeLast();
    _restoreSnapshot(nextSnap);
    _updateUndoRedoFlags();
  }

  void _restoreSnapshot(Map<String, dynamic> snap) {
    final tplMap = Map<String, dynamic>.from(snap['template'] as Map);
    final restored = IdCardTemplateModel.fromMap(tplMap);
    template.value = restored;
    printSideBySideFold.value = restored.printSideBySideFold;
    foldGap.value = restored.foldGap;
    rotateVerticalFoldOnPrint.value = restored.rotateVerticalFoldOnPrint;
    final idx = schoolTemplates.indexWhere((t) => t.id == restored.id);
    if (idx >= 0) {
      schoolTemplates[idx] = restored;
    }
    final String side = snap['activeSide']?.toString() ?? 'front';
    if (activeSide.value != side) {
      activeSide.value = side;
    }
    final String sel = snap['selectedElement']?.toString() ?? 'select_element_placeholder';
    selectedElement.value = sel;
    _lastRecordedStateSignature = jsonEncode(restored.toMap());
    syncEditorTextControllers();
    refreshTemplate(syncLibraryList: true);
  }

  static const List<String> templateCategoryKeys = [
    'student_id',
    'exam_card',
    'library_card',
    'event_card',
    'staff_id',
    'visitor_pass',
    'custom',
  ];

  static List<Map<String, String>> get templateCategories => [
    {
      'key': 'student_id',
      'label': tr('cat_full_student_id', 'Kartu Pelajar / Mahasiswa'),
    },
    {
      'key': 'exam_card',
      'label': tr('cat_full_exam_card', 'Kartu Peserta Ujian'),
    },
    {
      'key': 'library_card',
      'label': tr('cat_full_library_card', 'Kartu Perpustakaan & Lab'),
    },
    {
      'key': 'event_card',
      'label': tr('cat_full_event_card', 'Kartu Panitia & Kegiatan'),
    },
    {
      'key': 'staff_id',
      'label': tr('cat_full_staff_id', 'Kartu Identitas Guru & Staf'),
    },
    {
      'key': 'visitor_pass',
      'label': tr('cat_full_visitor_pass', 'Kartu Tamu & Akses Gerbang'),
    },
    {
      'key': 'custom',
      'label': tr('cat_full_custom', 'Kartu Kustom Lainnya'),
    },
  ];

  static String categoryLabel(String cat, {String customLabel = ''}) {
    if (cat == 'custom' && customLabel.trim().isNotEmpty) {
      return customLabel.trim();
    }
    switch (cat) {
      case 'student_id':
        return tr('cat_student_id', 'Kartu Pelajar');
      case 'exam_card':
        return tr('cat_exam_card', 'Kartu Ujian');
      case 'library_card':
        return tr('cat_library_card', 'Perpustakaan');
      case 'event_card':
        return tr('cat_event_card', 'Panitia / Event');
      case 'staff_id':
        return tr('cat_staff_id', 'Guru & Staf');
      case 'visitor_pass':
        return tr('cat_visitor_pass', 'Kartu Tamu');
      default:
        return customLabel.trim().isNotEmpty ? customLabel.trim() : tr('cat_custom', 'Kustom');
    }
  }

  static String categoryLabelForTemplate(IdCardTemplateModel tpl) {
    return categoryLabel(tpl.category, customLabel: tpl.customCategoryLabel);
  }

  // ===========================================================================
  // HUMAN-READABLE & CONTEXT-AWARE ELEMENT NAMES & PLACEHOLDER DESCRIPTIONS
  // ===========================================================================

  String get dynamicIdFieldLabel {
    if (targetCategory.value == 'teacher') {
      return tr('teacher_id_field_label', 'NIP / NUPTK / ID Guru');
    } else if (targetCategory.value == 'staff') {
      return tr('staff_id_field_label', 'NIP / ID Staf TU');
    }
    return tr('student_id_field_label', 'NISN / No. Induk Siswa');
  }

  String get dynamicNameFieldLabel {
    if (targetCategory.value == 'teacher') {
      return tr('teacher_name_field_label', 'Nama Lengkap Guru');
    } else if (targetCategory.value == 'staff') {
      return tr('staff_name_field_label', 'Nama Lengkap Staf');
    }
    return tr('student_name_field_label', 'Nama Lengkap Siswa');
  }

  String get dynamicPhotoFieldLabel {
    if (targetCategory.value == 'teacher') {
      return tr('teacher_photo_field_label', 'Foto Profil Guru');
    } else if (targetCategory.value == 'staff') {
      return tr('staff_photo_field_label', 'Foto Profil Staf');
    }
    return tr('student_photo_field_label', 'Foto Profil Siswa');
  }

  String get dynamicClassOrRoleFieldLabel {
    if (targetCategory.value == 'teacher') {
      return tr('teacher_role_field_label', 'Jabatan / Mapel Guru');
    } else if (targetCategory.value == 'staff') {
      return tr('staff_role_field_label', 'Jabatan / Bagian Staf');
    }
    return tr('student_class_field_label', 'Nama Kelas Siswa');
  }

  String? automaticFieldHelperDescription(String elementKey) {
    final String roleWord = targetCategory.value == 'teacher' ? 'guru' : (targetCategory.value == 'staff' ? 'staf' : 'siswa');
    switch (elementKey) {
      case 'name_element':
        return 'Otomatis menampilkan Nama Lengkap dari setiap $roleWord yang dipilih saat mencetak.';
      case 'nisn_nip_element':
        return targetCategory.value == 'student' ? 'Otomatis menampilkan Nomor Induk / NISN dari setiap siswa (Contoh: 0084512390).' : 'Otomatis menampilkan NIP / NUPTK / Nomor Registrasi dari setiap $roleWord.';
      case 'class_position_element':
        return targetCategory.value == 'student' ? 'Otomatis menampilkan Nama Kelas / Rombel dari setiap siswa (Contoh: X MIPA 1).' : 'Otomatis menampilkan Jabatan / Tugas dari setiap $roleWord.';
      case 'photo_element':
        return 'Otomatis memuat Foto Profil dari setiap $roleWord yang dicetak.';
      case 'school_name_element':
        return 'Otomatis menampilkan Nama Resmi Sekolah Anda.';
      case 'school_logo_element':
        return 'Otomatis menampilkan Logo Resmi Sekolah Anda.';
      default:
        return null;
    }
  }

  List<({String token, String label, String desc})> get dynamicVariableChips {
    if (targetCategory.value == 'teacher') {
      return const [
        (token: '{teacher_name}', label: 'Nama Guru', desc: 'Nama lengkap guru'),
        (token: '{teacher_id}', label: 'NIP / ID Guru', desc: 'Nomor induk / kode guru'),
        (token: '{role_name}', label: 'Jabatan / Mapel', desc: 'Jabatan atau mata pelajaran'),
        (token: '{user_id}', label: 'ID Presensi Sistem', desc: 'ID unik akun presensi'),
        (token: '{school_name}', label: 'Nama Sekolah', desc: 'Nama institusi sekolah'),
        (token: '{academic_year}', label: 'Tahun Ajaran', desc: 'Tahun ajaran aktif'),
      ];
    } else if (targetCategory.value == 'staff') {
      return const [
        (token: '{staff_name}', label: 'Nama Staf', desc: 'Nama lengkap staf TU'),
        (token: '{staff_id}', label: 'NIP / ID Staf', desc: 'Nomor induk / registrasi staf'),
        (token: '{role_name}', label: 'Jabatan / Bagian', desc: 'Posisi atau bagian tugas'),
        (token: '{user_id}', label: 'ID Presensi Sistem', desc: 'ID unik akun presensi'),
        (token: '{school_name}', label: 'Nama Sekolah', desc: 'Nama institusi sekolah'),
        (token: '{academic_year}', label: 'Tahun Ajaran', desc: 'Tahun ajaran aktif'),
      ];
    }
    return const [
      (token: '{student_name}', label: 'Nama Siswa', desc: 'Nama lengkap siswa'),
      (token: '{student_id}', label: 'NISN / No. Induk', desc: 'Nomor Induk Siswa / NISN'),
      (token: '{class_name}', label: 'Nama Kelas', desc: 'Kelas siswa (mis. X MIPA 1)'),
      (token: '{user_id}', label: 'ID Presensi Sistem', desc: 'ID unik akun presensi'),
      (token: '{school_name}', label: 'Nama Sekolah', desc: 'Nama institusi sekolah'),
      (token: '{academic_year}', label: 'Tahun Ajaran', desc: 'Tahun ajaran aktif'),
    ];
  }

  List<({String key, String label, String template, String subtitle})> get qrDataPresets {
    final String idTitle = targetCategory.value == 'student' ? 'NISN / No. Induk Siswa' : 'NIP / ID Pegawai';
    final String idToken = targetCategory.value == 'student' ? '{student_id}' : (targetCategory.value == 'teacher' ? '{teacher_id}' : '{staff_id}');
    final String nameToken = targetCategory.value == 'student' ? '{student_name}' : (targetCategory.value == 'teacher' ? '{teacher_name}' : '{staff_name}');
    final String classToken = targetCategory.value == 'student' ? '{class_name}' : '{role_name}';
    final String classTitle = targetCategory.value == 'student' ? 'Nama Kelas' : 'Jabatan';

    return [
      (
        key: 'system_id',
        label: 'ID Sistem / Presensi',
        template: '{user_id}',
        subtitle: 'Standar scan presensi & ujian SkulHub',
      ),
      (
        key: 'official_id',
        label: idTitle,
        template: idToken,
        subtitle: 'Scan berdasarkan nomor induk ($idToken)',
      ),
      (
        key: 'full_name',
        label: 'Nama Lengkap',
        template: nameToken,
        subtitle: 'Scan berisi nama pemilik kartu',
      ),
      (
        key: 'class_or_role',
        label: classTitle,
        template: classToken,
        subtitle: 'Scan berisi informasi ${classTitle.toLowerCase()}',
      ),
      (
        key: 'combined_summary',
        label: 'Ringkasan Identitas Lengkap',
        template: '$idToken | $nameToken | $classToken',
        subtitle: 'Gabungan Nomor Induk, Nama, dan $classTitle',
      ),
    ];
  }

  bool isCodeElementKey(String elementKey) {
    if (elementKey == 'qr_code_element') return true;
    final el = getElementByKey(elementKey);
    if (el != null && (el.shapeType == 'qr' || el.shapeType == 'barcode')) {
      return true;
    }
    return false;
  }

  IdCardElement? getElementByKey(String elementKey, {IdCardLayoutModel? inLayout}) {
    final layout = inLayout ?? activeLayout;
    if (elementKey.startsWith('custom_label_')) {
      final idx = int.tryParse(elementKey.replaceAll('custom_label_', '')) ?? 1;
      if (idx >= 1 && idx <= layout.customLabels.length) {
        return layout.customLabels[idx - 1];
      }
      return null;
    }
    if (elementKey.startsWith('custom_shape_')) {
      final idx = int.tryParse(elementKey.replaceAll('custom_shape_', '')) ?? 1;
      if (idx >= 1 && idx <= layout.customShapes.length) {
        return layout.customShapes[idx - 1];
      }
      return null;
    }
    if (elementKey.startsWith('custom_image_')) {
      final idx = int.tryParse(elementKey.replaceAll('custom_image_', '')) ?? 1;
      if (idx >= 1 && idx <= layout.customImages.length) {
        return layout.customImages[idx - 1];
      }
      return null;
    }
    switch (elementKey) {
      case 'photo_element':
        return layout.photo;
      case 'qr_code_element':
        return layout.qrCode;
      case 'name_element':
        return layout.name;
      case 'nisn_nip_element':
        return layout.nisn;
      case 'class_position_element':
        return layout.className;
      case 'school_logo_element':
        return layout.schoolLogo;
      case 'school_name_element':
        return layout.schoolName;
      default:
        return null;
    }
  }

  void renameElementTitle(IdCardElement el, String newTitle) {
    recordUndoSnapshot();
    el.elementTitle = newTitle.trim();
    syncEditorTextControllers();
    refreshTemplate();
  }

  String elementDisplayLabel(String elementKey) {
    final layout = activeLayout;
    final foundEl = getElementByKey(elementKey);
    if (foundEl != null && foundEl.elementTitle.trim().isNotEmpty) {
      return foundEl.elementTitle.trim();
    }
    switch (elementKey) {
      case 'select_element_placeholder':
        return tr('choose_element', 'Pilih Elemen');
      case 'photo_element':
        return dynamicPhotoFieldLabel;
      case 'qr_code_element':
        if (layout.qrCode.codeType == 'barcode') {
          return 'Barcode Utama';
        }
        return tr('user_qr_code_field_label', 'QR Code Utama');
      case 'name_element':
        return dynamicNameFieldLabel;
      case 'nisn_nip_element':
        return dynamicIdFieldLabel;
      case 'class_position_element':
        return dynamicClassOrRoleFieldLabel;
      case 'school_logo_element':
        return tr('school_logo_field_label', 'Logo Sekolah');
      case 'school_name_element':
        return tr('school_name_field_label', 'Nama Sekolah');
      default:
        if (elementKey.startsWith('custom_label_')) {
          final idx = int.tryParse(elementKey.replaceAll('custom_label_', '')) ?? 1;
          if (idx >= 1 && idx <= layout.customLabels.length) {
            final raw = layout.customLabels[idx - 1].label.replaceAll('\n', ' ').trim();
            final snippet = raw.length > 16 ? '${raw.substring(0, 16)}…' : raw;
            if (snippet.isNotEmpty) {
              return '${tr("text_layer_prefix", "Teks")}: "$snippet"';
            }
          }
          return '${tr("custom_label", "Teks Kustom")} #$idx';
        }
        if (elementKey.startsWith('custom_shape_')) {
          final idx = int.tryParse(elementKey.replaceAll('custom_shape_', '')) ?? 1;
          String typeName = tr('shape_rectangle', 'Kotak');
          if (idx >= 1 && idx <= layout.customShapes.length) {
            final st = layout.customShapes[idx - 1].shapeType;
            if (st == 'circle') {
              typeName = tr('shape_circle', 'Lingkaran');
            } else if (st == 'pill' || st == 'line') {
              typeName = tr('shape_line_pill', 'Garis / Kapsul');
            } else if (st == 'qr') {
              typeName = 'QR Code Ekstra';
            } else if (st == 'barcode') {
              typeName = 'Barcode Ekstra';
            }
          }
          return '$typeName #$idx';
        }
        if (elementKey.startsWith('custom_image_')) {
          final idx = int.tryParse(elementKey.replaceAll('custom_image_', '')) ?? 1;
          return '${tr("custom_image", "Gambar")} #$idx';
        }
        return tr(elementKey, elementKey);
    }
  }

  String get activeRunningYear {
    final yr = setting.schoolSetting.value?.runningYear ?? '';
    if (yr.trim().isNotEmpty) return yr.trim();
    final nowY = DateTime.now().year;
    return '$nowY/${nowY + 1}';
  }

  static String resolveDynamicCardText(
    String rawText, {
    required IdCardPrintItem item,
    required String schoolName,
    required String runningYear,
  }) {
    if (!rawText.contains('{')) return rawText;
    return rawText
        .replaceAll('{student_name}', item.name)
        .replaceAll('{teacher_name}', item.name)
        .replaceAll('{staff_name}', item.name)
        .replaceAll('{name}', item.name)
        .replaceAll('{student_id}', item.idNumber)
        .replaceAll('{teacher_id}', item.idNumber)
        .replaceAll('{staff_id}', item.idNumber)
        .replaceAll('{nisn}', item.idNumber)
        .replaceAll('{nip}', item.idNumber)
        .replaceAll('{id}', item.idNumber)
        .replaceAll('{class_name}', item.subLabel)
        .replaceAll('{role_name}', item.subLabel)
        .replaceAll('{role}', item.subLabel)
        .replaceAll('{class}', item.subLabel)
        .replaceAll('{user_id}', item.userId)
        .replaceAll('{school_name}', schoolName)
        .replaceAll('{school}', schoolName)
        .replaceAll('{academic_year}', runningYear)
        .replaceAll('{year}', runningYear);
  }

  static String resolveDynamicCodePayload(
    IdCardElement codeEl, {
    required IdCardPrintItem item,
    required String schoolName,
    required String runningYear,
  }) {
    final String templateStr = codeEl.codeData.trim().isNotEmpty ? codeEl.codeData.trim() : (codeEl.label.trim().isNotEmpty ? codeEl.label.trim() : '{user_id}');
    final String resolved = resolveDynamicCardText(
      templateStr,
      item: item,
      schoolName: schoolName,
      runningYear: runningYear,
    ).trim();
    if (resolved.isNotEmpty && resolved != '-') {
      return resolved;
    }
    return item.userId.isNotEmpty ? item.userId : 'SKULHUB';
  }

  List<IdCardTemplateModel> get filteredSchoolTemplates {
    final f = selectedCategoryFilter.value;
    if (f == 'all') return schoolTemplates;
    return schoolTemplates.where((t) => t.category == f).toList();
  }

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

  List<IdCardPrintItem> get activePreviewItems {
    final List<IdCardPrintItem> items = [];
    if (targetCategory.value == 'student') {
      final selectedSet = selectedStudentIdsToPrint.toSet();
      for (final admission in availableStudentsForPrint) {
        if (admission.id != null && selectedSet.contains(admission.id)) {
          final u = studentUserMap[admission.userId];
          final String regId = (u?.regId ?? '').trim();
          items.add(
            IdCardPrintItem(
              id: admission.id ?? '',
              userId: admission.userId ?? admission.id ?? 'NO_ID',
              name: admission.name ?? u?.name ?? '-',
              idNumber: regId.isNotEmpty ? regId : '-',
              subLabel: admission.className ?? '-',
              imageUrl: normalizeValidImageUrl(u?.image),
            ),
          );
        }
      }
    } else {
      final selectedSet = selectedStaffIdsToPrint.toSet();
      final String fallbackRole = targetCategory.value == 'teacher' ? tr("teacher", "GURU").toUpperCase() : tr("staff_tu", "STAF TU").toUpperCase();
      for (final u in availableStaffForPrint) {
        if (u.id != null && selectedSet.contains(u.id)) {
          final String regId = (u.regId ?? '').trim();
          items.add(
            IdCardPrintItem(
              id: u.id ?? '',
              userId: u.id ?? 'NO_ID',
              name: u.name ?? '-',
              idNumber: regId.isNotEmpty ? regId : '-',
              subLabel: (u.occupation != null && u.occupation!.isNotEmpty) ? u.occupation! : fallbackRole,
              imageUrl: normalizeValidImageUrl(u.image),
            ),
          );
        }
      }
    }
    return items;
  }

  IdCardPrintItem get currentPreviewItem {
    final list = activePreviewItems;
    if (list.isNotEmpty) {
      final int idx = previewItemIndex.value.clamp(0, list.length - 1);
      return list[idx];
    }
    if (targetCategory.value == 'teacher') {
      return IdCardPrintItem(
        id: 'sample_teacher',
        userId: 'TCH-19850412',
        name: 'SITI AMINAH, M.Pd.',
        idNumber: '19850412 201001 2 003',
        subLabel: 'GURU MATEMATIKA',
        imageUrl: null,
      );
    } else if (targetCategory.value == 'staff') {
      return IdCardPrintItem(
        id: 'sample_staff',
        userId: 'STF-19900815',
        name: 'BUDI SANTOSO, S.Kom.',
        idNumber: '19900815 201502 1 001',
        subLabel: 'ADMINISTRASI TU',
        imageUrl: null,
      );
    }
    return IdCardPrintItem(
      id: 'sample_student',
      userId: 'STD-0084512390',
      name: 'AHMAD FAUZI',
      idNumber: '0084512390',
      subLabel: 'X MIPA 1',
      imageUrl: null,
    );
  }

  void nextPreviewItem() {
    final list = activePreviewItems;
    if (list.isEmpty) return;
    previewItemIndex.value = (previewItemIndex.value + 1) % list.length;
  }

  void prevPreviewItem() {
    final list = activePreviewItems;
    if (list.isEmpty) return;
    previewItemIndex.value = (previewItemIndex.value - 1 + list.length) % list.length;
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
    bgUrlTextController.dispose();
    elementTitleTextController.dispose();
    customLabelTextController.dispose();
    codeDataTextController.dispose();
    for (final c in _colorControllers.values) {
      c.dispose();
    }
    _colorControllers.clear();
    super.onClose();
  }

  IdCardLayoutModel get activeFrontLayout {
    if (template.value == null) return IdCardLayoutModel.defaultFrontVertical();
    return template.value!.activeOrientation == 'vertical' ? template.value!.verticalFront : template.value!.horizontalFront;
  }

  IdCardLayoutModel get activeBackLayout {
    if (template.value == null) return IdCardLayoutModel.defaultBackVertical();
    return template.value!.activeOrientation == 'vertical' ? template.value!.verticalBack : template.value!.horizontalBack;
  }

  IdCardLayoutModel layoutForSide(String side) {
    return side == 'back' ? activeBackLayout : activeFrontLayout;
  }

  IdCardLayoutModel get activeLayout {
    return activeSide.value == 'front' ? activeFrontLayout : activeBackLayout;
  }

  List<IdCardElement> get _allElementsInActiveLayout {
    final l = activeLayout;
    return [
      l.photo,
      l.qrCode,
      l.name,
      l.nisn,
      l.className,
      l.schoolLogo,
      l.schoolName,
      ...l.customLabels,
      ...l.customImages,
      ...l.customShapes,
    ];
  }

  void refreshTemplate({bool syncLibraryList = false}) {
    if (template.value != null) {
      template.value!.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
      template.value!.frontPrintAlign = frontPrintAlign.value;
      template.value!.backPrintAlign = backPrintAlign.value;
      template.value!.mirrorBackRowOrder = mirrorBackRowOrder.value;
      template.value!.printSideBySideFold = printSideBySideFold.value;
      template.value!.foldGap = foldGap.value;
      template.value!.rotateVerticalFoldOnPrint = rotateVerticalFoldOnPrint.value;
    }
    template.refresh();
    if (syncLibraryList) {
      schoolTemplates.refresh();
    }
  }

  void setTargetCategory(String category) {
    if (targetCategory.value == category) return;
    targetCategory.value = category;
    previewItemIndex.value = 0;
    if (category == 'teacher' || category == 'staff') {
      fetchStaffForPrint(category);
    }
  }

  void switchOrientation(String newOrientation) {
    if (template.value != null && template.value!.activeOrientation != newOrientation) {
      recordUndoSnapshot();
      template.value!.activeOrientation = newOrientation;
      _resetSelectedElementIfOutOfBounds();
      syncEditorTextControllers();
      refreshTemplate(syncLibraryList: true);
    }
  }

  void switchSide(int pageIndex) {
    final newSide = pageIndex == 0 ? 'front' : 'back';
    if (activeSide.value == newSide && !previewSideBySide.value) return;
    activeSide.value = newSide;
    _resetSelectedElementIfOutOfBounds();
    syncEditorTextControllers();
    refreshTemplate();
  }

  /// Mengubah mode tata letak cetak antara Lipat PVC Berdampingan (`true`)
  /// atau Halaman Terpisah / Bolak-Balik (`false`).
  void setPrintSideBySideFold(bool value) {
    if (printSideBySideFold.value == value) return;
    recordUndoSnapshot();
    printSideBySideFold.value = value;
    if (template.value != null) {
      template.value!.printSideBySideFold = value;
    }
    if (value) {
      previewSideBySide.value = true;
    }
    refreshTemplate();
  }

  /// Mengatur jarak spasi (pt) antara Sisi Depan dan Sisi Belakang pada mode lipat PVC (default 5.0)
  void setFoldGap(double value) {
    final double clamped = double.parse(value.clamp(0.0, 40.0).toStringAsFixed(1));
    if (foldGap.value == clamped) return;
    foldGap.value = clamped;
    if (template.value != null) {
      template.value!.foldGap = clamped;
    }
    refreshTemplate();
  }

  /// Mengatur apakah kartu Vertikal pada mode lipat PVC dirotasi menjadi bentuk vertikal (2 kolom) saat dicetak
  void setRotateVerticalFoldOnPrint(bool value) {
    if (rotateVerticalFoldOnPrint.value == value) return;
    recordUndoSnapshot();
    rotateVerticalFoldOnPrint.value = value;
    if (template.value != null) {
      template.value!.rotateVerticalFoldOnPrint = value;
    }
    refreshTemplate();
  }

  /// Memilih elemen pada sisi tertentu (`front` atau `back`) baik saat mode 1 sisi maupun berdampingan
  void selectElementOnCanvasSide(String side, String elementKey) {
    final bool sideChanged = activeSide.value != side;
    final bool elChanged = selectedElement.value != elementKey;
    if (sideChanged) {
      activeSide.value = side;
    }
    selectedElement.value = elementKey;
    if (elementKey != 'select_element_placeholder') {
      activeEditorTab.value = 1;
    }
    syncEditorTextControllers();
    if (sideChanged || elChanged) {
      refreshTemplate();
    }
  }

  void selectElementOnCanvas(String elementKey) {
    selectElementOnCanvasSide(activeSide.value, elementKey);
  }

  void _resetSelectedElementIfOutOfBounds() {
    selectedElement.value = 'select_element_placeholder';
    isSnappedHorizontalCenter.value = false;
    isSnappedVerticalCenter.value = false;
  }

  // ===========================================================================
  // INTERACTIVE DRAG & DROP, RESIZE, SIMPLE LAYERING & DYNAMIC QR/BARCODE
  // ===========================================================================

  void moveElementByDelta(
    IdCardElement el,
    double dx,
    double dy,
    double cardW,
    double cardH, {
    bool isText = false,
    bool isShape = false,
  }) {
    final double elemH = isText ? (el.fontSize * 1.35).clamp(10.0, cardH) : el.h;
    final double minX = isShape ? -el.w * 0.65 : 0.0;
    final double maxX = isShape ? cardW - 4.0 : math.max(0.0, cardW - 8.0);
    final double minY = isShape ? -el.h * 0.65 : 0.0;
    final double maxY = isShape ? cardH - 4.0 : math.max(0.0, cardH - 8.0);

    double nextX = (el.x + dx).clamp(minX, maxX);
    double nextY = (el.y + dy).clamp(minY, maxY);

    bool snappedX = false;
    bool snappedY = false;

    if (snapToCenterEnabled.value) {
      final double targetCenterX = (cardW - el.w) / 2.0;
      final double targetCenterY = (cardH - elemH) / 2.0;

      if ((nextX - targetCenterX).abs() < 2.2) {
        nextX = targetCenterX;
        snappedX = true;
      }
      if ((nextY - targetCenterY).abs() < 2.2) {
        nextY = targetCenterY;
        snappedY = true;
      }
    }

    el.x = double.parse(nextX.toStringAsFixed(1));
    el.y = double.parse(nextY.toStringAsFixed(1));
    if (isSnappedVerticalCenter.value != snappedX) {
      isSnappedVerticalCenter.value = snappedX;
    }
    if (isSnappedHorizontalCenter.value != snappedY) {
      isSnappedHorizontalCenter.value = snappedY;
    }
    refreshTemplate();
  }

  void nudgeSelectedElement(
    IdCardElement el,
    double dx,
    double dy,
    double cardW,
    double cardH,
  ) {
    recordUndoSnapshot();
    el.x = double.parse((el.x + dx).toStringAsFixed(1));
    el.y = double.parse((el.y + dy).toStringAsFixed(1));
    refreshTemplate();
  }

  void sendElementToBack(IdCardElement target) {
    recordUndoSnapshot();
    final all = _allElementsInActiveLayout;
    for (final item in all) {
      if (!identical(item, target) && item.zIndex <= 2) {
        item.zIndex += 2;
      }
    }
    target.zIndex = 1;
    refreshTemplate();
  }

  void sendElementToTop(IdCardElement target) {
    recordUndoSnapshot();
    final all = _allElementsInActiveLayout;
    int maxZ = 1;
    for (final item in all) {
      if (!identical(item, target) && item.zIndex > maxZ) {
        maxZ = item.zIndex;
      }
    }
    target.zIndex = (maxZ + 1).clamp(1, 50);
    refreshTemplate();
  }

  void bringElementForward(IdCardElement el) {
    recordUndoSnapshot();
    el.zIndex = (el.zIndex + 1).clamp(1, 50);
    refreshTemplate();
  }

  void sendElementBackward(IdCardElement el) {
    recordUndoSnapshot();
    el.zIndex = (el.zIndex - 1).clamp(1, 50);
    refreshTemplate();
  }

  void addVectorShape(String shapeType) {
    recordUndoSnapshot();
    final layout = activeLayout;
    final bool isVert = template.value?.activeOrientation == 'vertical';
    final double cardW = isVert ? 153.0 : 244.0;
    final double cardH = isVert ? 244.0 : 153.0;

    IdCardElement newShape;
    if (shapeType == 'circle') {
      newShape = IdCardElement(
        shapeType: 'circle',
        x: double.parse(((cardW - 54) / 2).toStringAsFixed(1)),
        y: double.parse(((cardH - 54) / 2).toStringAsFixed(1)),
        w: 54,
        h: 54,
        colorHex: '#DBEAFE',
        borderColorHex: '#3B82F6',
        borderWidth: 1.0,
        zIndex: 1,
      );
    } else if (shapeType == 'pill' || shapeType == 'line') {
      newShape = IdCardElement(
        shapeType: 'pill',
        x: double.parse(((cardW - 90) / 2).toStringAsFixed(1)),
        y: double.parse((cardH * 0.45).toStringAsFixed(1)),
        w: 90,
        h: 6,
        colorHex: '#3B82F6',
        borderRadius: 6,
        borderWidth: 0,
        zIndex: 2,
      );
    } else if (shapeType == 'qr') {
      newShape = IdCardElement(
        elementTitle: 'QR Code #${layout.customShapes.length + 1}',
        shapeType: 'qr',
        codeType: 'qr',
        codeData: targetCategory.value == 'student' ? '{student_id}' : '{teacher_id}',
        x: double.parse(((cardW - 42) / 2).toStringAsFixed(1)),
        y: double.parse(((cardH - 42) / 2).toStringAsFixed(1)),
        w: 42,
        h: 42,
        colorHex: '#0F172A',
        bgColorHex: '#FFFFFF',
        borderRadius: 4,
        zIndex: 6,
      );
    } else if (shapeType == 'barcode') {
      newShape = IdCardElement(
        elementTitle: 'Barcode #${layout.customShapes.length + 1}',
        shapeType: 'barcode',
        codeType: 'barcode',
        codeData: targetCategory.value == 'student' ? '{student_id}' : '{teacher_id}',
        x: double.parse(((cardW - 96) / 2).toStringAsFixed(1)),
        y: double.parse(((cardH - 28) / 2).toStringAsFixed(1)),
        w: 96,
        h: 28,
        colorHex: '#0F172A',
        bgColorHex: '#FFFFFF',
        borderRadius: 3,
        zIndex: 6,
      );
    } else {
      newShape = IdCardElement(
        shapeType: 'rectangle',
        x: double.parse(((cardW - 110) / 2).toStringAsFixed(1)),
        y: double.parse(((cardH - 42) / 2).toStringAsFixed(1)),
        w: 110,
        h: 42,
        colorHex: '#F1F5F9',
        borderColorHex: '#CBD5E1',
        borderWidth: 0.8,
        borderRadius: 8,
        zIndex: 1,
      );
    }

    layout.customShapes.add(newShape);
    selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
  }

  void setElementCodeType(IdCardElement el, String newCodeType) {
    if (el.codeType == newCodeType && (el.shapeType != 'qr' && el.shapeType != 'barcode')) {
      return;
    }
    recordUndoSnapshot();
    el.codeType = newCodeType;
    if (el.shapeType == 'qr' || el.shapeType == 'barcode') {
      el.shapeType = newCodeType;
    }
    if (newCodeType == 'barcode') {
      if ((el.w - el.h).abs() < 8) {
        el.w = math.max(76.0, el.w * 1.9);
        el.h = math.max(22.0, (el.h * 0.62).roundToDouble());
      }
    } else {
      final double side = math.min(64.0, math.max(32.0, math.min(el.w, el.h * 1.4)));
      el.w = double.parse(side.toStringAsFixed(1));
      el.h = double.parse(side.toStringAsFixed(1));
    }
    refreshTemplate();
  }

  void setElementCodeData(
    IdCardElement el,
    String newDataTemplate, {
    bool recordUndo = true,
  }) {
    if (recordUndo) {
      recordUndoSnapshot();
    }
    el.codeData = newDataTemplate;
    if (el.shapeType == 'qr' || el.shapeType == 'barcode') {
      el.label = newDataTemplate;
    }
    syncEditorTextControllers();
    refreshTemplate();
  }

  void insertVariableIntoCodeData(IdCardElement el, String variableToken) {
    recordUndoSnapshot();
    final curr = el.codeData.trim();
    if (curr.isEmpty || curr == '{user_id}') {
      el.codeData = variableToken;
    } else if (el.codeData.endsWith(' ')) {
      el.codeData = '${el.codeData}$variableToken';
    } else {
      el.codeData = '${el.codeData} - $variableToken';
    }
    if (el.shapeType == 'qr' || el.shapeType == 'barcode') {
      el.label = el.codeData;
    }
    syncEditorTextControllers();
    refreshTemplate();
  }

  void insertVariableIntoSelectedText(IdCardElement el, String variableToken) {
    recordUndoSnapshot();
    if (el.label.trim().isEmpty) {
      el.label = variableToken;
    } else if (el.label.endsWith(' ') || el.label.endsWith('\n')) {
      el.label = '${el.label}$variableToken';
    } else {
      el.label = '${el.label} $variableToken';
    }
    syncEditorTextControllers();
    refreshTemplate();
  }

  void clearSnapGuides() {
    if (isSnappedVerticalCenter.value || isSnappedHorizontalCenter.value) {
      isSnappedVerticalCenter.value = false;
      isSnappedHorizontalCenter.value = false;
    }
  }

  void resizeElementByDelta(
    IdCardElement el,
    double dw,
    double dh,
    double cardW,
    double cardH, {
    bool isText = false,
    bool isQR = false,
    bool isShape = false,
    bool widthOnly = false,
  }) {
    final bool isSquareQr = isQR && el.codeType != 'barcode' && el.shapeType != 'barcode';
    final double minW = isShape ? 4.0 : 16.0;
    final double maxW = isShape ? cardW * 1.5 : cardW;
    final double nextW = (el.w + dw).clamp(minW, maxW);
    el.w = double.parse(nextW.toStringAsFixed(1));

    if (widthOnly) {
      if (isSquareQr) el.h = el.w;
      refreshTemplate();
      return;
    }

    if (isText) {
      if (dh.abs() > 0.2) {
        final double nextFont = (el.fontSize + (dh * 0.25)).clamp(5.0, 42.0);
        el.fontSize = double.parse(nextFont.toStringAsFixed(1));
      }
    } else if (isSquareQr) {
      el.h = el.w;
    } else {
      final double minH = isShape ? 2.0 : 12.0;
      final double maxH = isShape ? cardH * 1.5 : cardH;
      final double nextH = (el.h + dh).clamp(minH, maxH);
      el.h = double.parse(nextH.toStringAsFixed(1));
    }
    refreshTemplate();
  }

  void _ensureReadableTextContrast(IdCardElement el, IdCardLayoutModel layout) {
    if (el.bgColorHex.trim().isNotEmpty) return;
    final String col = el.colorHex.trim().toUpperCase();
    final bool isWhiteText = col == '#FFFFFF' || col == '#F8FAFC' || col == '#FFF';
    final bool isInsideDarkBanner = layout.backgroundUrl.isEmpty && layout.headerBannerColorHex.isNotEmpty && layout.headerBannerHeight > 0 && (el.y + 4) < layout.headerBannerHeight;

    if (isWhiteText && !isInsideDarkBanner) {
      el.colorHex = '#0F172A';
    } else if (!isWhiteText && (col == '#0F172A' || col == '#000000' || col == '#1E293B') && isInsideDarkBanner) {
      final bool overLightShape = layout.customShapes.any(
        (s) => s.isVisible && (s.colorHex.toUpperCase() == '#FFFFFF' || s.colorHex.toUpperCase() == '#F8FAFC') && el.x >= s.x - 4 && el.x <= s.x + s.w && el.y >= s.y - 4 && el.y <= s.y + s.h,
      );
      if (!overLightShape) {
        el.colorHex = '#FFFFFF';
      }
    }
  }

  void onTapToolboxChip({
    required String elementType,
    required double cardW,
    required double cardH,
  }) {
    final layout = activeLayout;

    void activateOrSelectFixedElement(
      IdCardElement el,
      String key, {
      double? defW,
      double? defH,
      bool isText = false,
    }) {
      if (el.isVisible) {
        selectElementOnCanvas(key);
        return;
      }
      recordUndoSnapshot();
      el.isVisible = true;
      if (defW != null && el.w <= 0) el.w = defW;
      if (defH != null && el.h <= 0) el.h = defH;
      if (el.x < 0 || el.x > cardW - 8) {
        el.x = double.parse(
          ((cardW - el.w) / 2).clamp(4.0, cardW - 16.0).toStringAsFixed(1),
        );
      }
      if (el.y < 0 || el.y > cardH - 8) {
        el.y = double.parse((cardH * 0.35).clamp(4.0, cardH - 16.0).toStringAsFixed(1));
      }
      if (isText) {
        _ensureReadableTextContrast(el, layout);
      }
      selectElementOnCanvas(key);
      refreshTemplate();
    }

    switch (elementType) {
      case 'photo_element':
        activateOrSelectFixedElement(layout.photo, 'photo_element', defW: 48, defH: 62);
        return;
      case 'qr_code_element':
        activateOrSelectFixedElement(layout.qrCode, 'qr_code_element', defW: 42, defH: 42);
        return;
      case 'name_element':
        activateOrSelectFixedElement(
          layout.name,
          'name_element',
          defW: 120,
          isText: true,
        );
        return;
      case 'nisn_nip_element':
        activateOrSelectFixedElement(
          layout.nisn,
          'nisn_nip_element',
          defW: 90,
          isText: true,
        );
        return;
      case 'class_position_element':
        activateOrSelectFixedElement(
          layout.className,
          'class_position_element',
          defW: 90,
          isText: true,
        );
        return;
      case 'school_logo_element':
        activateOrSelectFixedElement(
          layout.schoolLogo,
          'school_logo_element',
          defW: 26,
          defH: 26,
        );
        return;
      case 'school_name_element':
        activateOrSelectFixedElement(
          layout.schoolName,
          'school_name_element',
          defW: 130,
          isText: true,
        );
        return;
      default:
        dropToolboxElementOntoCanvas(
          elementType: elementType,
          localPositionOnCard: Offset(cardW * 0.25, cardH * 0.35),
          cardW: cardW,
          cardH: cardH,
        );
    }
  }

  void dropToolboxElementOntoCanvas({
    required String elementType,
    required Offset localPositionOnCard,
    required double cardW,
    required double cardH,
    String? targetSide,
  }) {
    recordUndoSnapshot();
    if (targetSide != null && activeSide.value != targetSide) {
      activeSide.value = targetSide;
    }
    final layout = activeLayout;
    final double dropX = localPositionOnCard.dx.clamp(4.0, math.max(4.0, cardW - 36.0));
    final double dropY = localPositionOnCard.dy.clamp(4.0, math.max(4.0, cardH - 20.0));

    void placeFixedElement(
      IdCardElement el,
      String key, {
      double? defW,
      double? defH,
      bool isText = false,
    }) {
      el.isVisible = true;
      if (defW != null && el.w <= 0) el.w = defW;
      if (defH != null && el.h <= 0) el.h = defH;
      el.x = double.parse(
        (dropX - (el.w * 0.35)).clamp(2.0, math.max(2.0, cardW - el.w)).toStringAsFixed(1),
      );
      el.y = double.parse(
        (dropY - 8.0).clamp(2.0, math.max(2.0, cardH - 16.0)).toStringAsFixed(1),
      );
      if (isText) {
        _ensureReadableTextContrast(el, layout);
      }
      selectElementOnCanvas(key);
      refreshTemplate();
    }

    switch (elementType) {
      case 'photo_element':
        placeFixedElement(layout.photo, 'photo_element', defW: 48, defH: 62);
        break;
      case 'qr_code_element':
        placeFixedElement(layout.qrCode, 'qr_code_element', defW: 42, defH: 42);
        break;
      case 'name_element':
        placeFixedElement(layout.name, 'name_element', defW: 120, isText: true);
        break;
      case 'nisn_nip_element':
        placeFixedElement(layout.nisn, 'nisn_nip_element', defW: 90, isText: true);
        break;
      case 'class_position_element':
        placeFixedElement(layout.className, 'class_position_element', defW: 90, isText: true);
        break;
      case 'school_logo_element':
        placeFixedElement(
          layout.schoolLogo,
          'school_logo_element',
          defW: 26,
          defH: 26,
        );
        break;
      case 'school_name_element':
        placeFixedElement(
          layout.schoolName,
          'school_name_element',
          defW: 130,
          isText: true,
        );
        break;
      case 'new_shape_rectangle':
        layout.customShapes.add(
          IdCardElement(
            shapeType: 'rectangle',
            x: double.parse(dropX.toStringAsFixed(1)),
            y: double.parse(dropY.toStringAsFixed(1)),
            w: 100,
            h: 36,
            colorHex: '#E0E7FF',
            borderColorHex: '#6366F1',
            borderWidth: 0.8,
            borderRadius: 6,
            zIndex: 1,
          ),
        );
        selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
        break;
      case 'new_shape_circle':
        layout.customShapes.add(
          IdCardElement(
            shapeType: 'circle',
            x: double.parse(dropX.toStringAsFixed(1)),
            y: double.parse(dropY.toStringAsFixed(1)),
            w: 50,
            h: 50,
            colorHex: '#DBEAFE',
            borderColorHex: '#3B82F6',
            borderWidth: 0.8,
            zIndex: 1,
          ),
        );
        selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
        break;
      case 'new_shape_pill':
        layout.customShapes.add(
          IdCardElement(
            shapeType: 'pill',
            x: double.parse(dropX.toStringAsFixed(1)),
            y: double.parse(dropY.toStringAsFixed(1)),
            w: 90,
            h: 6,
            colorHex: '#3B82F6',
            borderRadius: 6,
            borderWidth: 0,
            zIndex: 2,
          ),
        );
        selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
        break;
      case 'new_custom_qr':
        layout.customShapes.add(
          IdCardElement(
            elementTitle: 'QR Code #${layout.customShapes.length + 1}',
            shapeType: 'qr',
            codeType: 'qr',
            codeData: targetCategory.value == 'student' ? '{student_id}' : '{teacher_id}',
            x: double.parse(dropX.toStringAsFixed(1)),
            y: double.parse(dropY.toStringAsFixed(1)),
            w: 42,
            h: 42,
            colorHex: '#0F172A',
            bgColorHex: '#FFFFFF',
            borderRadius: 4,
            zIndex: 6,
          ),
        );
        selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
        break;
      case 'new_custom_barcode':
        layout.customShapes.add(
          IdCardElement(
            elementTitle: 'Barcode #${layout.customShapes.length + 1}',
            shapeType: 'barcode',
            codeType: 'barcode',
            codeData: targetCategory.value == 'student' ? '{student_id}' : '{teacher_id}',
            x: double.parse(dropX.toStringAsFixed(1)),
            y: double.parse(dropY.toStringAsFixed(1)),
            w: 96,
            h: 28,
            colorHex: '#0F172A',
            bgColorHex: '#FFFFFF',
            borderRadius: 3,
            zIndex: 6,
          ),
        );
        selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
        break;
      case 'new_custom_label':
        layout.customLabels.add(
          IdCardElement(
            label: tr('new_text', 'Teks Baru'),
            x: double.parse(dropX.toStringAsFixed(1)),
            y: double.parse(dropY.toStringAsFixed(1)),
            w: 90,
            h: 16,
            fontSize: 8.5,
            colorHex: '#1E293B',
            isBold: true,
            zIndex: 10,
          ),
        );
        selectElementOnCanvas('custom_label_${layout.customLabels.length}');
        break;
    }
  }

  void duplicateSelectedCustomElement() {
    final sel = selectedElement.value;
    final layout = activeLayout;
    recordUndoSnapshot();
    if (sel.startsWith('custom_label_')) {
      final idx = int.tryParse(sel.replaceAll('custom_label_', '')) ?? 0;
      if (idx >= 1 && idx <= layout.customLabels.length) {
        final copy = layout.customLabels[idx - 1].clone()
          ..x += 8
          ..y += 8;
        layout.customLabels.add(copy);
        selectElementOnCanvas('custom_label_${layout.customLabels.length}');
      }
    } else if (sel.startsWith('custom_shape_')) {
      final idx = int.tryParse(sel.replaceAll('custom_shape_', '')) ?? 0;
      if (idx >= 1 && idx <= layout.customShapes.length) {
        final copy = layout.customShapes[idx - 1].clone()
          ..x += 8
          ..y += 8;
        layout.customShapes.add(copy);
        selectElementOnCanvas('custom_shape_${layout.customShapes.length}');
      }
    } else if (sel.startsWith('custom_image_')) {
      final idx = int.tryParse(sel.replaceAll('custom_image_', '')) ?? 0;
      if (idx >= 1 && idx <= layout.customImages.length) {
        final copy = layout.customImages[idx - 1].clone()
          ..x += 8
          ..y += 8;
        layout.customImages.add(copy);
        selectElementOnCanvas('custom_image_${layout.customImages.length}');
      }
    }
  }

  // ===========================================================================
  // EXPORT & IMPORT FILE .MSCARD (FORMAT JSON MULTI-TEMPLATE / SINGLE TEMPLATE)
  // ===========================================================================

  String getCurrentTemplateMscardJson() {
    final curr = template.value ?? IdCardTemplateModel.defaultTemplate();
    final Map<String, dynamic> payload = {
      'format': 'skulhub_mscard',
      'version': 2,
      'exported_at': DateTime.now().toIso8601String(),
      'template': curr.toMap(),
    };
    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  Future<void> exportCurrentTemplateAsMscard(BuildContext context) async {
    if (template.value == null) return;
    try {
      final String jsonStr = getCurrentTemplateMscardJson();
      final Uint8List bytes = Uint8List.fromList(utf8.encode(jsonStr));
      final String cleanName = template.value!.name.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_').replaceAll(RegExp(r'_+'), '_');
      final String fileName = '${cleanName.isNotEmpty ? cleanName : "id_card_template"}.mscard';

      if (kIsWeb) {
        await FileSaver.instance.saveFile(
          name: fileName,
          bytes: bytes,
          mimeType: MimeType.json,
        );
      } else {
        await FileSaver.instance.saveAs(
          name: fileName,
          bytes: bytes,
          fileExtension: 'mscard',
          mimeType: MimeType.json,
        );
      }

      if (context.mounted) {
        AppSnackbar.success(
          context,
          tr('mscard_exported_successfully', 'File .mscard berhasil diekspor'),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${tr("failed_to_export_mscard", "Gagal mengekspor .mscard")}: $e',
        );
      }
    }
  }

  Future<void> importTemplateFromMscardFile(BuildContext context) async {
    try {
      final FilePickerResult? result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['mscard', 'json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;

      final PlatformFile file = result.files.first;
      final Uint8List? bytes = file.bytes;
      if (bytes == null || bytes.isEmpty) return;

      final String rawJson = utf8.decode(bytes, allowMalformed: true);
      if (context.mounted) {
        await importTemplateFromMscardJsonString(rawJson, context);
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${tr("failed_to_import_mscard", "Gagal mengimpor file .mscard")}: $e',
        );
      }
    }
  }

  Future<bool> importTemplateFromMscardJsonString(
    String rawJson,
    BuildContext context,
  ) async {
    try {
      final dynamic decoded = jsonDecode(rawJson.trim());
      if (decoded is! Map) {
        throw const FormatException('Invalid .mscard JSON object');
      }
      final Map<String, dynamic> map = Map<String, dynamic>.from(decoded);

      final List<IdCardTemplateModel> importedList = [];
      final int nowMs = DateTime.now().millisecondsSinceEpoch;

      if (map['templates'] is List) {
        int idx = 0;
        for (final item in (map['templates'] as List)) {
          if (item is Map) {
            final tpl = IdCardTemplateModel.fromMap(
              Map<String, dynamic>.from(item),
            );
            tpl.id = 'tpl_mscard_${nowMs}_${++idx}';
            tpl.isLegacyMigrated = false;
            importedList.add(tpl);
          }
        }
      } else if (map['template'] is Map) {
        final tpl = IdCardTemplateModel.fromMap(
          Map<String, dynamic>.from(map['template'] as Map),
        );
        tpl.id = 'tpl_mscard_$nowMs';
        tpl.isLegacyMigrated = false;
        importedList.add(tpl);
      } else {
        final tpl = IdCardTemplateModel.fromMap(map);
        tpl.id = 'tpl_mscard_$nowMs';
        tpl.isLegacyMigrated = false;
        importedList.add(tpl);
      }

      if (importedList.isEmpty) {
        throw const FormatException('No valid template found in .mscard');
      }

      for (final tpl in importedList.reversed) {
        schoolTemplates.insert(0, tpl);
      }
      _applySelectedTemplateModel(importedList.first);
      await _persistTemplatesToFirestore();

      if (context.mounted) {
        AppSnackbar.success(
          context,
          tr('mscard_imported_successfully', 'Template .mscard berhasil diimpor'),
        );
      }
      return true;
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${tr("failed_to_import_mscard", "Gagal mengimpor file .mscard")}: $e',
        );
      }
      return false;
    }
  }

  Future<void> applyProfessionalPreset(
    IdCardTemplateModel preset, {
    required bool addAsNewTemplate,
    BuildContext? context,
  }) async {
    if (addAsNewTemplate || template.value == null) {
      final copy = preset.clone(
        newId: 'tpl_preset_${DateTime.now().millisecondsSinceEpoch}',
        newName: preset.name,
      );
      schoolTemplates.insert(0, copy);
      _applySelectedTemplateModel(copy);
    } else {
      recordUndoSnapshot();
      final curr = template.value!;
      curr.activeOrientation = preset.activeOrientation;
      curr.verticalFront = preset.verticalFront.clone();
      curr.verticalBack = preset.verticalBack.clone();
      curr.horizontalFront = preset.horizontalFront.clone();
      curr.horizontalBack = preset.horizontalBack.clone();
      syncEditorTextControllers();
      refreshTemplate(syncLibraryList: true);
    }
    if (context != null && context.mounted) {
      await saveSettingsOnly(context);
    }
  }

  // ===========================================================================
  // MANAJEMEN MULTI-TEMPLATE SEKOLAH (DENGAN AUTO-MIGRASI TEMPLATE LAMA)
  // ===========================================================================

  Future<void> fetchIdCardTemplate() async {
    if (_isFetchingTemplate) return;
    _isFetchingTemplate = true;
    try {
      final settingsCol = dbRefs.settingRef.collection('settings');
      final results = await Future.wait([
        settingsCol.doc('id_card_templates_library').get(),
        settingsCol.doc('id_card_template').get(),
      ]);

      final libraryDoc = results[0];
      final legacyDoc = results[1];

      final List<IdCardTemplateModel> loadedList = [];
      String? savedActiveId;

      if (libraryDoc.exists && libraryDoc.data() != null) {
        final libData = libraryDoc.data()!;
        savedActiveId = libData['active_template_id']?.toString();
        if (libData['templates'] is List) {
          for (final raw in (libData['templates'] as List)) {
            if (raw is Map) {
              loadedList.add(
                IdCardTemplateModel.fromMap(Map<String, dynamic>.from(raw)),
              );
            }
          }
        }
      }

      if (legacyDoc.exists && legacyDoc.data() != null) {
        final legacyData = legacyDoc.data()!;
        final legacyTemplate = IdCardTemplateModel.fromMap(
          legacyData,
          fallbackId: 'legacy_id_card',
          fallbackName: tr('legacy_template_default_name', 'Template Kartu Sekolah'),
          markAsLegacy: true,
        );

        final bool alreadyInLibrary = loadedList.any(
          (t) => t.id == legacyTemplate.id || t.id == 'legacy_id_card' || t.isLegacyMigrated,
        );

        if (!alreadyInLibrary) {
          loadedList.insert(0, legacyTemplate);
          savedActiveId ??= legacyTemplate.id;
        }
      }

      if (loadedList.isEmpty) {
        loadedList.addAll(IdCardTemplateModel.builtInProfessionalPresets());
      } else {
        for (final preset in IdCardTemplateModel.builtInProfessionalPresets()) {
          if (!loadedList.any(
            (t) => t.id == preset.id || t.category == preset.category,
          )) {
            loadedList.add(preset);
          }
        }
      }

      schoolTemplates.assignAll(loadedList);

      final IdCardTemplateModel chosen =
          loadedList.firstWhereOrNull(
            (t) => t.id == savedActiveId,
          ) ??
          loadedList.first;

      _applySelectedTemplateModel(chosen);
    } catch (e) {
      debugPrint('Error fetching ID Card templates library: $e');
      final presets = IdCardTemplateModel.builtInProfessionalPresets();
      schoolTemplates.assignAll(presets);
      _applySelectedTemplateModel(presets.first);
    } finally {
      _isFetchingTemplate = false;
    }
  }

  void _applySelectedTemplateModel(IdCardTemplateModel model) {
    clearUndoHistory();
    activeTemplateId.value = model.id;
    template.value = model;
    frontPrintAlign.value = model.frontPrintAlign;
    backPrintAlign.value = model.backPrintAlign;
    mirrorBackRowOrder.value = model.mirrorBackRowOrder;
    printSideBySideFold.value = model.printSideBySideFold;
    foldGap.value = model.foldGap;
    rotateVerticalFoldOnPrint.value = model.rotateVerticalFoldOnPrint;
    selectedElement.value = 'select_element_placeholder';
    if (model.category == 'staff_id' && targetCategory.value == 'student') {
      setTargetCategory('teacher');
    } else if ((model.category == 'student_id' || model.category == 'exam_card' || model.category == 'library_card') && targetCategory.value != 'student') {
      setTargetCategory('student');
    }
    syncEditorTextControllers();
    template.refresh();
    schoolTemplates.refresh();
  }

  void selectSchoolTemplate(String id) {
    final found = schoolTemplates.firstWhereOrNull((t) => t.id == id);
    if (found == null) return;
    _applySelectedTemplateModel(found);
  }

  Future<void> createNewTemplate({
    required String name,
    required String category,
    required String orientation,
    String customCategoryLabel = '',
    BuildContext? context,
  }) async {
    final String newId = 'tpl_${category}_${DateTime.now().millisecondsSinceEpoch}';
    final String cleanName = name.trim().isNotEmpty ? name.trim() : tr('new_card_template', 'Template Baru');

    IdCardTemplateModel newTpl;
    if (category == 'exam_card') {
      newTpl = IdCardTemplateModel.defaultExamTemplate(
        id: newId,
        name: cleanName,
      );
    } else if (category == 'library_card' || category == 'event_card' || category == 'visitor_pass' || category == 'staff_id' || category == 'custom') {
      newTpl = IdCardTemplateModel.defaultEventOrLibraryTemplate(
        id: newId,
        name: cleanName,
        category: category,
        customCategoryLabel: customCategoryLabel.trim(),
      );
    } else {
      newTpl =
          IdCardTemplateModel.defaultTemplate(
              id: newId,
              name: cleanName,
            )
            ..category = category
            ..customCategoryLabel = customCategoryLabel.trim();
    }
    newTpl.activeOrientation = orientation;

    schoolTemplates.insert(0, newTpl);
    _applySelectedTemplateModel(newTpl);
    if (context != null && context.mounted) {
      await saveSettingsOnly(context);
    }
  }

  Future<void> duplicateCurrentTemplate({
    String? customName,
    BuildContext? context,
  }) async {
    final curr = template.value;
    if (curr == null) return;
    final String newId = 'tpl_copy_${DateTime.now().millisecondsSinceEpoch}';
    final String newName = (customName != null && customName.trim().isNotEmpty) ? customName.trim() : '${curr.name} (${tr("copy_suffix", "Salinan")})';

    final copy = curr.clone(newId: newId, newName: newName);
    schoolTemplates.insert(0, copy);
    _applySelectedTemplateModel(copy);
    if (context != null && context.mounted) {
      await saveSettingsOnly(context);
    }
  }

  Future<void> updateTemplateMeta({
    required String templateId,
    required String newName,
    required String newCategory,
    String newCustomCategoryLabel = '',
    BuildContext? context,
  }) async {
    final found = schoolTemplates.firstWhereOrNull((t) => t.id == templateId);
    if (found == null) return;
    if (newName.trim().isNotEmpty) found.name = newName.trim();
    found.category = newCategory;
    found.customCategoryLabel = newCategory == 'custom' ? newCustomCategoryLabel.trim() : '';
    found.updatedAtMs = DateTime.now().millisecondsSinceEpoch;
    refreshTemplate(syncLibraryList: true);
    if (context != null && context.mounted) {
      await saveSettingsOnly(context);
    }
  }

  Future<void> deleteSchoolTemplate(
    String templateId,
    BuildContext context,
  ) async {
    if (schoolTemplates.length <= 1) {
      AppSnackbar.error(
        context,
        tr('min_one_active_template_warning', 'Minimal harus ada 1 template aktif'),
      );
      return;
    }
    schoolTemplates.removeWhere((t) => t.id == templateId);
    if (activeTemplateId.value == templateId && schoolTemplates.isNotEmpty) {
      _applySelectedTemplateModel(schoolTemplates.first);
    } else {
      schoolTemplates.refresh();
    }
    await saveSettingsOnly(context);
  }

  Future<void> fetchGlobalTemplates() async {
    try {
      final snap = await FirebaseFirestore.instance.collection('global_id_card_templates').get();
      globalTemplates.value = snap.docs
          .map(
            (doc) => IdCardGlobalTemplateModel.fromMap({...doc.data(), 'id': doc.id}),
          )
          .toList();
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
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );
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
    previewItemIndex.value = 0;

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
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );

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
    final allIds = availableClassroomsForPrint.map((c) => c.id ?? '').where((id) => id.isNotEmpty).toSet().toList();
    if (selectedClassIdsToPrint.length == allIds.length && selectedClassIdsToPrint.toSet().containsAll(allIds)) {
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
    studentUserMap.clear();
    previewItemIndex.value = 0;
    searchStudentQuery.value = '';
  }

  Future<void> _fetchStudentsForSelectedClasses() async {
    final int currentToken = ++_studentFetchToken;

    if (selectedClassIdsToPrint.isEmpty) {
      isFetchingStudents.value = false;
      availableStudentsForPrint.clear();
      selectedStudentIdsToPrint.clear();
      studentUserMap.clear();
      previewItemIndex.value = 0;
      searchStudentQuery.value = '';
      return;
    }

    isFetchingStudents.value = true;
    searchStudentQuery.value = '';

    await Future.delayed(const Duration(milliseconds: 90));
    if (currentToken != _studentFetchToken) return;

    try {
      final List<String> uniqueClassIds = selectedClassIdsToPrint.toSet().toList();
      final Map<String, StudentAdmissionModel> uniqueAdmissions = {};

      String? activeYear = setting.schoolSetting.value?.runningYear;
      Query query = dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active');
      if (activeYear != null) {
        query = query.where('running_year', isEqualTo: activeYear);
      }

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
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );

      availableStudentsForPrint.value = targetAdmissions;
      selectedStudentIdsToPrint.value = targetAdmissions.map((e) => e.id ?? '').where((id) => id.isNotEmpty).toSet().toList();
      previewItemIndex.value = 0;

      final List<String> userIds = targetAdmissions.map((e) => e.userId ?? '').where((id) => id.isNotEmpty).toSet().toList();
      if (userIds.isNotEmpty) {
        final users = await UserService.getUserByListId(userIds);
        if (currentToken != _studentFetchToken) return;
        studentUserMap.assignAll({
          for (final u in users)
            if (u.id != null) u.id!: u,
        });
      }
    } catch (e) {
      debugPrint("Error fetching students: $e");
    } finally {
      if (currentToken == _studentFetchToken) {
        isFetchingStudents.value = false;
      }
    }
  }

  Map<String, dynamic> _serializeCurrentTemplate() {
    if (template.value != null) {
      template.value!.frontPrintAlign = frontPrintAlign.value;
      template.value!.backPrintAlign = backPrintAlign.value;
      template.value!.mirrorBackRowOrder = mirrorBackRowOrder.value;
      template.value!.printSideBySideFold = printSideBySideFold.value;
    }
    return {
      ...template.value!.toMap(),
      'front_print_align': frontPrintAlign.value,
      'back_print_align': backPrintAlign.value,
      'mirror_back_row_order': mirrorBackRowOrder.value,
      'print_side_by_side_fold': printSideBySideFold.value,
      'fold_gap': foldGap.value,
      'rotate_vertical_fold_on_print': rotateVerticalFoldOnPrint.value,
    };
  }

  Future<void> _persistTemplatesToFirestore() async {
    if (template.value == null) return;
    final currentMap = _serializeCurrentTemplate();

    final idx = schoolTemplates.indexWhere((t) => t.id == template.value!.id);
    if (idx >= 0) {
      schoolTemplates[idx] = template.value!;
    } else {
      schoolTemplates.insert(0, template.value!);
    }

    final settingsCol = dbRefs.settingRef.collection('settings');
    await Future.wait([
      settingsCol.doc('id_card_templates_library').set({
        'active_template_id': template.value!.id,
        'updated_at': FieldValue.serverTimestamp(),
        'templates': schoolTemplates.map((t) => t.toMap()).toList(),
      }),
      settingsCol.doc('id_card_template').set(currentMap),
    ]);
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
      await _persistTemplatesToFirestore();
      if (context.mounted) {
        AppSnackbar.success(
          context,
          tr("design_settings_saved_successfully", "Pengaturan desain berhasil disimpan"),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${tr("failed_to_save", "Gagal menyimpan")}: $e",
        );
      }
    } finally {
      isSaving.value = false;
    }
  }

  // ===========================================================================
  // PRINT DIALOG (`Printing.layoutPdf`) & DIRECT DOWNLOAD (`FileSaver`)
  // MENGGUNAKAN PURE DART VECTOR PDF 1.4 ENGINE YANG CEPAT & 100% WYSIWYG
  // ===========================================================================

  PdfPageFormat _getPaperFormat(String sizeName) {
    switch (sizeName) {
      case 'F4':
        return const PdfPageFormat(21.5 * PdfPageFormat.cm, 33.0 * PdfPageFormat.cm);
      case 'Legal':
        return PdfPageFormat.legal;
      case 'A4':
      default:
        return PdfPageFormat.a4;
    }
  }

  Future<void> saveTemplateAndPrintIdCards(
    BuildContext context, {
    bool directDownload = false,
  }) async {
    if (isPrinting.value || isSaving.value || template.value == null) return;
    final now = DateTime.now();
    if (_lastPrintTriggerTime != null && now.difference(_lastPrintTriggerTime!).inMilliseconds < 1000) {
      return;
    }
    _lastPrintTriggerTime = now;

    if (!printFront.value && !printBack.value) {
      if (context.mounted) {
        AppSnackbar.error(
          context,
          tr("select_at_least_one_side_to_print", "Pilih minimal satu sisi kartu untuk dicetak"),
        );
      }
      return;
    }

    if (targetCategory.value == 'student') {
      if (isFetchingStudents.value) return;
      if (selectedClassIdsToPrint.isEmpty) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            tr("select_at_least_one_class_to_print", "Pilih minimal satu kelas terlebih dahulu"),
          );
        }
        return;
      }
      if (selectedStudentIdsToPrint.isEmpty) {
        if (context.mounted) {
          AppSnackbar.error(
            context,
            tr("no_student_selected_for_print", "Belum ada siswa yang dipilih untuk dicetak"),
          );
        }
        return;
      }
    } else {
      if (isFetchingStaff.value) return;
      if (selectedStaffIdsToPrint.isEmpty) {
        String roleLabel = targetCategory.value == 'teacher' ? tr("teacher", "Guru") : tr("staff_tu", "Staf TU");
        if (context.mounted) {
          AppSnackbar.error(
            context,
            AppHelper.translate("no_role_selected_for_print", args: [roleLabel]),
          );
        }
        return;
      }
    }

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
          if (context.mounted) {
            AppSnackbar.error(
              context,
              tr("no_student_selected_for_print", "Belum ada siswa yang dipilih"),
            );
          }
          return;
        }

        final List<String> missingUserIds = targetAdmissions.map((e) => e.userId ?? '').where((id) => id.isNotEmpty && !studentUserMap.containsKey(id)).toSet().toList();
        if (missingUserIds.isNotEmpty) {
          final users = await UserService.getUserByListId(missingUserIds);
          for (final u in users) {
            if (u.id != null) studentUserMap[u.id!] = u;
          }
        }

        for (var admission in targetAdmissions) {
          final u = studentUserMap[admission.userId];
          final String regId = (u?.regId ?? '').trim();
          printItems.add(
            IdCardPrintItem(
              id: admission.id ?? '',
              userId: admission.userId ?? admission.id ?? 'NO_ID',
              name: admission.name ?? u?.name ?? '-',
              idNumber: regId.isNotEmpty ? regId : '-',
              subLabel: admission.className ?? '-',
              imageUrl: normalizeValidImageUrl(u?.image),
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
          String roleLabel = targetCategory.value == 'teacher' ? tr("teacher", "Guru") : tr("staff_tu", "Staf TU");
          if (context.mounted) {
            AppSnackbar.error(
              context,
              AppHelper.translate(
                "no_role_selected_for_print",
                args: [roleLabel],
              ),
            );
          }
          return;
        }

        for (var u in targetStaff) {
          String fallbackRole = targetCategory.value == 'teacher' ? tr("teacher", "GURU").toUpperCase() : tr("staff_tu", "STAF TU").toUpperCase();
          final String regId = (u.regId ?? '').trim();
          printItems.add(
            IdCardPrintItem(
              id: u.id ?? '',
              userId: u.id ?? 'NO_ID',
              name: u.name ?? '-',
              idNumber: regId.isNotEmpty ? regId : '-',
              subLabel: (u.occupation != null && u.occupation!.isNotEmpty) ? u.occupation! : fallbackRole,
              imageUrl: normalizeValidImageUrl(u.image),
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
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              content: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 20.0,
                  horizontal: 12.0,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const LoadingAnimationWidget(),
                    const SizedBox(height: 20),
                    Text(
                      tr("preparing_pdf_document", "Menyiapkan Dokumen PDF..."),
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Obx(
                      () => Text(
                        AppHelper.translate(
                          "processing_cards_progress",
                          args: [
                            printProgress.value.toString(),
                            printTotal.value.toString(),
                          ],
                        ),
                        style: TextStyle(
                          fontSize: 13,
                          color: Theme.of(context).colorScheme.onSurface.withOpacity(0.7),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }

      await _persistTemplatesToFirestore();

      final Uint8List pdfBytes = await _PureDartIdCardPdfBuilder.buildCardsPdf(
        items: printItems,
        templateData: template.value!,
        schoolName: setting.schoolSetting.value?.name ?? tr("school_name_placeholder", "SMA NEGERI 1 ARJASA"),
        runningYear: activeRunningYear,
        schoolLogoUrl: normalizeValidImageUrl(setting.schoolSetting.value?.logo),
        printFront: printFront.value,
        printBack: printBack.value,
        printSideBySideFold: printSideBySideFold.value,
        foldGap: foldGap.value,
        rotateVerticalFoldOnPrint: rotateVerticalFoldOnPrint.value,
        frontAlign: frontPrintAlign.value,
        backAlign: backPrintAlign.value,
        mirrorBackRowOrder: mirrorBackRowOrder.value,
        onProgress: (done) {
          printProgress.value = done;
        },
      );

      if (isDialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        isDialogOpen = false;
      }

      final String cleanTplName = template.value!.name.replaceAll(RegExp(r'[^a-zA-Z0-9_\-]'), '_').replaceAll(RegExp(r'_+'), '_');
      final String dateStr = DateFormat('dd-MM-yyyy_HHmm').format(DateTime.now());
      final String fileName = 'Kartu_${cleanTplName}_${targetCategory.value.toUpperCase()}_$dateStr';

      if (directDownload) {
        if (kIsWeb) {
          await FileSaver.instance.saveFile(
            name: fileName,
            bytes: pdfBytes,
            fileExtension: 'pdf',
            mimeType: MimeType.pdf,
          );
        } else {
          await FileSaver.instance.saveAs(
            name: fileName,
            bytes: pdfBytes,
            fileExtension: 'pdf',
            mimeType: MimeType.pdf,
          );
        }
        if (context.mounted) {
          AppSnackbar.success(
            context,
            tr("pdf_report_printed_successfully", "Dokumen PDF berhasil diunduh"),
          );
        }
      } else {
        final PdfPageFormat selectedPaperFormat = _getPaperFormat(template.value!.paperSize);
        await Printing.layoutPdf(
          format: selectedPaperFormat,
          onLayout: (PdfPageFormat format) async => pdfBytes,
          name: fileName,
        );
      }
    } catch (e) {
      if (isDialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        isDialogOpen = false;
      }
      if (context.mounted) {
        AppSnackbar.error(
          context,
          '${tr("failed_to_print_card", "Gagal mencetak kartu")}: $e',
        );
      }
    } finally {
      if (isDialogOpen && context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      isPrinting.value = false;
    }
  }
}

// =============================================================================
// PURE DART VECTOR PDF 1.4 BUILDER UNTUK ID CARD & KARTU MULTI-KEPERLUAN (100% WYSIWYG):
// - Mendukung Mode Lipat PVC Berdampingan (`printSideBySideFold`: Sisi Belakang tepat
//   di samping Sisi Depan dengan garis lipat tengah) maupun Mode Halaman Terpisah (Duplex).
// =============================================================================
class _PureDartIdCardPdfBuilder {
  static const List<int> _helveticaWidths = [
    278,
    278,
    355,
    556,
    556,
    889,
    667,
    191,
    333,
    333,
    389,
    584,
    278,
    333,
    278,
    278,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    278,
    278,
    584,
    584,
    584,
    556,
    1015,
    667,
    667,
    722,
    722,
    667,
    611,
    778,
    722,
    278,
    500,
    667,
    556,
    833,
    722,
    778,
    667,
    778,
    722,
    667,
    611,
    722,
    667,
    944,
    667,
    667,
    611,
    278,
    278,
    278,
    469,
    556,
    333,
    556,
    556,
    500,
    556,
    556,
    278,
    556,
    556,
    222,
    222,
    500,
    222,
    833,
    556,
    556,
    556,
    556,
    333,
    500,
    278,
    556,
    500,
    722,
    500,
    500,
    500,
    334,
    260,
    334,
    584,
  ];

  static const List<int> _helveticaBoldWidths = [
    278,
    333,
    474,
    556,
    556,
    889,
    722,
    238,
    333,
    333,
    389,
    584,
    278,
    333,
    278,
    278,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    556,
    333,
    333,
    584,
    584,
    584,
    611,
    975,
    722,
    722,
    722,
    722,
    667,
    611,
    778,
    722,
    278,
    556,
    722,
    611,
    833,
    722,
    778,
    667,
    778,
    722,
    667,
    611,
    722,
    667,
    944,
    667,
    667,
    611,
    333,
    278,
    333,
    584,
    556,
    333,
    556,
    611,
    556,
    611,
    556,
    333,
    611,
    611,
    278,
    278,
    556,
    278,
    889,
    611,
    611,
    611,
    611,
    389,
    556,
    333,
    611,
    556,
    778,
    556,
    556,
    500,
    389,
    280,
    389,
    584,
  ];

  static double measureHelveticaTextWidth(
    String text,
    double fontSize, {
    required bool isBold,
  }) {
    final table = isBold ? _helveticaBoldWidths : _helveticaWidths;
    int totalUnits = 0;
    for (int i = 0; i < text.length; i++) {
      final int code = text.codeUnitAt(i);
      if (code >= 32 && code <= 126) {
        totalUnits += table[code - 32];
      } else {
        totalUnits += 556;
      }
    }
    return (totalUnits / 1000.0) * fontSize;
  }

  static List<String> wrapTextLines(
    String rawText,
    double maxWidth,
    double fontSize, {
    required bool isBold,
  }) {
    final List<String> rawLines = rawText.split('\n');
    final List<String> wrappedLines = [];
    final double effectiveMaxW = math.max(12.0, maxWidth);

    for (final rl in rawLines) {
      final trimmed = rl.trimRight();
      if (trimmed.isEmpty) {
        wrappedLines.add('');
        continue;
      }
      if (measureHelveticaTextWidth(trimmed, fontSize, isBold: isBold) <= effectiveMaxW) {
        wrappedLines.add(trimmed);
      } else {
        final words = trimmed.split(' ');
        String currentLine = '';
        for (final word in words) {
          if (currentLine.isEmpty) {
            currentLine = word;
          } else {
            final candidate = '$currentLine $word';
            if (measureHelveticaTextWidth(candidate, fontSize, isBold: isBold) <= effectiveMaxW) {
              currentLine = candidate;
            } else {
              wrappedLines.add(currentLine);
              currentLine = word;
            }
          }
        }
        if (currentLine.isNotEmpty) {
          wrappedLines.add(currentLine);
        }
      }
    }
    return wrappedLines;
  }

  static ({double w, double h}) _paperDimensions(String sizeName) {
    switch (sizeName) {
      case 'F4':
        return (w: 609.45, h: 935.43); // 215mm x 330mm
      case 'Legal':
        return (w: 612.0, h: 1008.0); // 8.5in x 14in
      case 'A4':
      default:
        return (w: 595.28, h: 841.89); // 210mm x 297mm
    }
  }

  static String _esc(String input) {
    final sanitized = input.replaceAll('–', '-').replaceAll('—', '-').replaceAll('•', '|').replaceAll(RegExp(r'[^\x20-\x7E]'), '');
    return sanitized.replaceAll('\\', '\\\\').replaceAll('(', '\\(').replaceAll(')', '\\)');
  }

  static ({double r, double g, double b}) _parseHexRgb(
    String hexStr, {
    double defR = 0.0,
    double defG = 0.0,
    double defB = 0.0,
  }) {
    try {
      String h = hexStr.replaceAll('#', '').trim();
      if (h.length == 8) h = h.substring(2);
      if (h.length == 6) {
        final int val = int.parse(h, radix: 16);
        final double r = ((val >> 16) & 0xFF) / 255.0;
        final double g = ((val >> 8) & 0xFF) / 255.0;
        final double b = (val & 0xFF) / 255.0;
        return (r: r, g: g, b: b);
      }
    } catch (_) {}
    return (r: defR, g: defG, b: defB);
  }

  static String _rgbStr(String hexStr) {
    final c = _parseHexRgb(hexStr);
    return '${c.r.toStringAsFixed(3)} ${c.g.toStringAsFixed(3)} ${c.b.toStringAsFixed(3)}';
  }

  static String _bytesToHex(Uint8List bytes) {
    const String hexDigits = '0123456789ABCDEF';
    final charCodes = Uint8List(bytes.length * 2 + 1);
    int j = 0;
    for (int i = 0; i < bytes.length; i++) {
      final int b = bytes[i];
      charCodes[j++] = hexDigits.codeUnitAt(b >> 4);
      charCodes[j++] = hexDigits.codeUnitAt(b & 0x0F);
    }
    charCodes[j] = 0x3E; // '>' EOD marker for ASCIIHexDecode
    return String.fromCharCodes(charCodes);
  }

  static Future<ui.Image?> _loadUiImageFromUrl(String cleanUrl) async {
    try {
      final completer = Completer<ui.Image?>();
      final ImageProvider provider = NetworkImage(cleanUrl);
      final ImageStream stream = provider.resolve(ImageConfiguration.empty);
      late ImageStreamListener listener;
      listener = ImageStreamListener(
        (ImageInfo info, bool _) {
          if (!completer.isCompleted) {
            completer.complete(info.image);
          }
          stream.removeListener(listener);
        },
        onError: (Object _, StackTrace? __) {
          if (!completer.isCompleted) {
            completer.complete(null);
          }
          stream.removeListener(listener);
        },
      );
      stream.addListener(listener);
      final ui.Image? resolved = await completer.future.timeout(
        const Duration(seconds: 10),
        onTimeout: () {
          stream.removeListener(listener);
          return null;
        },
      );
      if (resolved != null) return resolved;
    } catch (_) {}

    try {
      final resp = await http.get(Uri.parse(cleanUrl)).timeout(const Duration(seconds: 10));
      if (resp.statusCode == 200 && resp.bodyBytes.isNotEmpty) {
        final codec = await ui.instantiateImageCodec(resp.bodyBytes);
        final frame = await codec.getNextFrame();
        return frame.image;
      }
    } catch (_) {}
    return null;
  }

  static Future<_PdfDecodedImageXObject?> _fetchAndDecodeImageXObject(
    String url,
    String xObjectName, {
    int targetMaxWidth = 360,
  }) async {
    final cleanUrl = StudentIdCardPrintController.normalizeValidImageUrl(url);
    if (cleanUrl == null) return null;
    try {
      final ui.Image? srcImg = await _loadUiImageFromUrl(cleanUrl);
      if (srcImg == null) return null;

      final int srcW = srcImg.width;
      final int srcH = srcImg.height;
      if (srcW <= 0 || srcH <= 0) return null;

      final int targetW = (targetMaxWidth > 0 && srcW > targetMaxWidth) ? targetMaxWidth : srcW;
      final int targetH = math.max(1, (srcH * targetW / srcW).round());

      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawImageRect(
        srcImg,
        Rect.fromLTWH(0, 0, srcW.toDouble(), srcH.toDouble()),
        Rect.fromLTWH(0, 0, targetW.toDouble(), targetH.toDouble()),
        ui.Paint()..filterQuality = ui.FilterQuality.medium,
      );
      final picture = recorder.endRecording();
      final ui.Image rasterImg = await picture.toImage(targetW, targetH);

      ByteData? byteData;
      bool isStraightRgba = false;
      try {
        byteData = await rasterImg.toByteData(
          format: ui.ImageByteFormat.rawStraightRgba,
        );
        if (byteData != null) {
          isStraightRgba = true;
        }
      } catch (_) {
        isStraightRgba = false;
      }

      byteData ??= await rasterImg.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );

      rasterImg.dispose();
      picture.dispose();

      if (byteData == null) return null;

      final rgba = byteData.buffer.asUint8List();
      final int pixelCount = targetW * targetH;
      final rgb = Uint8List(pixelCount * 3);
      final alpha = Uint8List(pixelCount);
      bool hasTransparency = false;

      int src = 0;
      int dstRgb = 0;
      int dstAlpha = 0;
      while (src + 3 < rgba.length && dstAlpha < pixelCount) {
        final int r = rgba[src];
        final int g = rgba[src + 1];
        final int b = rgba[src + 2];
        final int a = rgba[src + 3];

        alpha[dstAlpha++] = a;
        if (a < 255) {
          hasTransparency = true;
        }

        if (a == 0) {
          rgb[dstRgb] = 255;
          rgb[dstRgb + 1] = 255;
          rgb[dstRgb + 2] = 255;
        } else if (!isStraightRgba && a < 255) {
          rgb[dstRgb] = ((r * 255) ~/ a).clamp(0, 255);
          rgb[dstRgb + 1] = ((g * 255) ~/ a).clamp(0, 255);
          rgb[dstRgb + 2] = ((b * 255) ~/ a).clamp(0, 255);
        } else {
          rgb[dstRgb] = r;
          rgb[dstRgb + 1] = g;
          rgb[dstRgb + 2] = b;
        }
        src += 4;
        dstRgb += 3;
      }

      return _PdfDecodedImageXObject(
        xObjectName: xObjectName,
        width: targetW,
        height: targetH,
        filterName: '/ASCIIHexDecode',
        asciiStreamData: _bytesToHex(rgb),
        alphaHexStreamData: hasTransparency ? _bytesToHex(alpha) : null,
      );
    } catch (_) {
      return null;
    }
  }

  static void _drawRoundedRectPath(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
    required double r,
  }) {
    final double radius = math.min(r, math.min(w / 2.0, h / 2.0));
    if (radius <= 0.5) {
      sb.write(
        '${x.toStringAsFixed(2)} ${y.toStringAsFixed(2)} '
        '${w.toStringAsFixed(2)} ${h.toStringAsFixed(2)} re ',
      );
      return;
    }
    const double k = 0.5522847498;
    final double c = radius * k;
    final double x0 = x;
    final double y0 = y;
    final double x1 = x + w;
    final double y1 = y + h;

    sb.write('${(x0 + radius).toStringAsFixed(2)} ${y0.toStringAsFixed(2)} m ');
    sb.write('${(x1 - radius).toStringAsFixed(2)} ${y0.toStringAsFixed(2)} l ');
    sb.write(
      '${(x1 - radius + c).toStringAsFixed(2)} ${y0.toStringAsFixed(2)} '
      '${x1.toStringAsFixed(2)} ${(y0 + radius - c).toStringAsFixed(2)} '
      '${x1.toStringAsFixed(2)} ${(y0 + radius).toStringAsFixed(2)} c ',
    );
    sb.write('${x1.toStringAsFixed(2)} ${(y1 - radius).toStringAsFixed(2)} l ');
    sb.write(
      '${x1.toStringAsFixed(2)} ${(y1 - radius + c).toStringAsFixed(2)} '
      '${(x1 - radius + c).toStringAsFixed(2)} ${y1.toStringAsFixed(2)} '
      '${(x1 - radius).toStringAsFixed(2)} ${y1.toStringAsFixed(2)} c ',
    );
    sb.write('${(x0 + radius).toStringAsFixed(2)} ${y1.toStringAsFixed(2)} l ');
    sb.write(
      '${(x0 + radius - c).toStringAsFixed(2)} ${y1.toStringAsFixed(2)} '
      '${x0.toStringAsFixed(2)} ${(y1 - radius + c).toStringAsFixed(2)} '
      '${x0.toStringAsFixed(2)} ${(y1 - radius).toStringAsFixed(2)} c ',
    );
    sb.write('${x0.toStringAsFixed(2)} ${(y0 + radius).toStringAsFixed(2)} l ');
    sb.write(
      '${x0.toStringAsFixed(2)} ${(y0 + radius - c).toStringAsFixed(2)} '
      '${(x0 + radius - c).toStringAsFixed(2)} ${y0.toStringAsFixed(2)} '
      '${(x0 + radius).toStringAsFixed(2)} ${y0.toStringAsFixed(2)} c h ',
    );
  }

  static void _drawEllipsePath(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
  }) {
    const double k = 0.5522847498;
    final double rx = w / 2.0;
    final double ry = h / 2.0;
    final double cx = x + rx;
    final double cy = y + ry;
    final double ox = rx * k;
    final double oy = ry * k;

    sb.write('${(cx + rx).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} m ');
    sb.write(
      '${(cx + rx).toStringAsFixed(2)} ${(cy + oy).toStringAsFixed(2)} '
      '${(cx + ox).toStringAsFixed(2)} ${(cy + ry).toStringAsFixed(2)} '
      '${cx.toStringAsFixed(2)} ${(cy + ry).toStringAsFixed(2)} c ',
    );
    sb.write(
      '${(cx - ox).toStringAsFixed(2)} ${(cy + ry).toStringAsFixed(2)} '
      '${(cx - rx).toStringAsFixed(2)} ${(cy + oy).toStringAsFixed(2)} '
      '${(cx - rx).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} c ',
    );
    sb.write(
      '${(cx - rx).toStringAsFixed(2)} ${(cy - oy).toStringAsFixed(2)} '
      '${(cx - ox).toStringAsFixed(2)} ${(cy - ry).toStringAsFixed(2)} '
      '${cx.toStringAsFixed(2)} ${(cy - ry).toStringAsFixed(2)} c ',
    );
    sb.write(
      '${(cx + ox).toStringAsFixed(2)} ${(cy - ry).toStringAsFixed(2)} '
      '${(cx + rx).toStringAsFixed(2)} ${(cy - oy).toStringAsFixed(2)} '
      '${(cx + rx).toStringAsFixed(2)} ${cy.toStringAsFixed(2)} c h ',
    );
  }

  static void _drawPersonPlaceholderVector(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
    required double borderRadius,
  }) {
    sb.writeln('0.933 0.933 0.933 rg');
    _drawRoundedRectPath(sb, x: x, y: y, w: w, h: h, r: borderRadius);
    sb.writeln('f');

    final double cx = x + w / 2.0;
    final double cy = y + h / 2.0;
    final double s = math.min(w, h) * 0.22;
    sb.writeln('1 1 1 rg');
    _drawRoundedRectPath(
      sb,
      x: cx - s * 0.45,
      y: cy + s * 0.1,
      w: s * 0.9,
      h: s * 0.9,
      r: s * 0.45,
    );
    sb.writeln('f');
    _drawRoundedRectPath(
      sb,
      x: cx - s * 0.85,
      y: cy - s * 0.85,
      w: s * 1.7,
      h: s * 0.78,
      r: s * 0.38,
    );
    sb.writeln('f');
  }

  static void _drawShieldPlaceholderVector(
    StringBuffer sb, {
    required double x,
    required double y,
    required double w,
    required double h,
  }) {
    final double cx = x + w / 2.0;
    final double cy = y + h / 2.0;
    final double r = math.min(w, h) * 0.38;
    sb.writeln('0.38 0.49 0.55 RG 1.1 w');
    _drawRoundedRectPath(
      sb,
      x: cx - r * 0.85,
      y: cy - r,
      w: r * 1.7,
      h: r * 2.0,
      r: r * 0.45,
    );
    sb.writeln('S');
  }

  static void _drawVectorQrOrBarcodeElement(
    StringBuffer sb, {
    required IdCardElement codeEl,
    required double cardLeft,
    required double cardBottom,
    required double cardH,
    required IdCardPrintItem item,
    required String schoolName,
    required String runningYear,
  }) {
    final double qx = cardLeft + codeEl.x;
    final double qy = cardBottom + cardH - codeEl.y - codeEl.h;
    final bool isBarcode = codeEl.codeType == 'barcode' || codeEl.shapeType == 'barcode';
    final String payload = StudentIdCardPrintController.resolveDynamicCodePayload(
      codeEl,
      item: item,
      schoolName: schoolName,
      runningYear: runningYear,
    );

    sb.writeln('q');
    if (codeEl.rotation != 0) {
      final double cx = qx + codeEl.w / 2.0;
      final double cy = qy + codeEl.h / 2.0;
      final double rad = -codeEl.rotation * math.pi / 180.0;
      final double cosA = math.cos(rad);
      final double sinA = math.sin(rad);
      sb.writeln(
        '1 0 0 1 ${cx.toStringAsFixed(2)} ${cy.toStringAsFixed(2)} cm '
        '${cosA.toStringAsFixed(4)} ${sinA.toStringAsFixed(4)} '
        '${(-sinA).toStringAsFixed(4)} ${cosA.toStringAsFixed(4)} 0 0 cm '
        '1 0 0 1 ${(-cx).toStringAsFixed(2)} ${(-cy).toStringAsFixed(2)} cm',
      );
    }

    if (codeEl.bgColorHex.isNotEmpty) {
      sb.writeln('${_rgbStr(codeEl.bgColorHex)} rg');
      _drawRoundedRectPath(
        sb,
        x: qx,
        y: qy,
        w: codeEl.w,
        h: codeEl.h,
        r: codeEl.borderRadius > 0 ? codeEl.borderRadius : 3,
      );
      sb.writeln('f');
    }

    final double pad = codeEl.bgColorHex.isNotEmpty ? 2.0 : 0.0;
    final double drawW = math.max(8.0, codeEl.w - pad * 2.0);
    final double drawH = math.max(8.0, codeEl.h - pad * 2.0);
    final double drawX = qx + pad;
    final double drawY = qy + pad;

    sb.writeln('${_rgbStr(codeEl.colorHex)} rg');
    try {
      final pw.Barcode generator = isBarcode ? pw.Barcode.code128() : pw.Barcode.qrCode();
      final elements = generator.make(
        payload.isNotEmpty ? payload : 'SKULHUB',
        width: drawW,
        height: drawH,
        drawText: false,
      );
      for (final elem in elements) {
        if (elem is pw.BarcodeBar && elem.black) {
          final double bx = drawX + elem.left;
          final double by = drawY + drawH - elem.top - elem.height;
          sb.write(
            '${bx.toStringAsFixed(2)} ${by.toStringAsFixed(2)} '
            '${elem.width.toStringAsFixed(2)} ${elem.height.toStringAsFixed(2)} re ',
          );
        }
      }
      sb.writeln('f');
    } catch (_) {}
    sb.writeln('Q');
  }

  /// Menggambar garis bantu lipat tengah (putus-putus) dan batas spasi lipatan antara kartu Depan & Belakang
  static void _drawPvcFoldCenterGuide(
    StringBuffer sb, {
    required double foldX,
    required double foldGap,
    required double cardBottom,
    required double cardH,
  }) {
    sb.writeln('q');
    if (foldGap > 0.5) {
      final double leftEdge = foldX - (foldGap / 2.0);
      final double rightEdge = foldX + (foldGap / 2.0);
      sb.writeln('0.82 0.85 0.90 RG 0.25 w [] 0 d');
      sb.writeln(
        '${leftEdge.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} m '
        '${leftEdge.toStringAsFixed(2)} ${(cardBottom + cardH).toStringAsFixed(2)} l S',
      );
      sb.writeln(
        '${rightEdge.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} m '
        '${rightEdge.toStringAsFixed(2)} ${(cardBottom + cardH).toStringAsFixed(2)} l S',
      );
    }
    // Garis putus-putus halus tepat di tengah spasi lipatan
    sb.writeln('[2.5 2.5] 0 d 0.58 0.64 0.72 RG 0.55 w');
    sb.writeln(
      '${foldX.toStringAsFixed(2)} ${(cardBottom - 3.5).toStringAsFixed(2)} m '
      '${foldX.toStringAsFixed(2)} ${(cardBottom + cardH + 3.5).toStringAsFixed(2)} l S',
    );
    sb.writeln('Q');
  }

  static void _drawSingleCardVector(
    StringBuffer sb, {
    required double cardLeft,
    required double cardBottom,
    required double cardW,
    required double cardH,
    required IdCardPrintItem item,
    required IdCardLayoutModel layout,
    required String schoolName,
    required String runningYear,
    required _PdfDecodedImageXObject? bgObj,
    required _PdfDecodedImageXObject? logoObj,
    required _PdfDecodedImageXObject? avatarObj,
    required Map<String, _PdfDecodedImageXObject> customImgObjs,
  }) {
    sb.writeln('q');
    sb.writeln(
      '${cardLeft.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} '
      '${cardW.toStringAsFixed(2)} ${cardH.toStringAsFixed(2)} re W n',
    );

    // 1. Background Warna Dasar Kartu
    sb.writeln(
      '${_rgbStr(layout.cardBgColorHex.isNotEmpty ? layout.cardBgColorHex : "#FFFFFF")} rg',
    );
    sb.writeln(
      '${cardLeft.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} '
      '${cardW.toStringAsFixed(2)} ${cardH.toStringAsFixed(2)} re f',
    );

    // 2. Background Image ATAU Vector Header Banner
    if (layout.backgroundUrl.isNotEmpty && bgObj != null) {
      sb.writeln(
        'q ${cardW.toStringAsFixed(2)} 0 0 ${cardH.toStringAsFixed(2)} '
        '${cardLeft.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} cm /${bgObj.xObjectName} Do Q',
      );
    } else if (layout.backgroundUrl.isEmpty) {
      if (layout.headerBannerColorHex.isNotEmpty && layout.headerBannerHeight > 0) {
        final double bh = layout.headerBannerHeight.clamp(0.0, cardH);
        sb.writeln('${_rgbStr(layout.headerBannerColorHex)} rg');
        sb.writeln(
          '${cardLeft.toStringAsFixed(2)} ${(cardBottom + cardH - bh).toStringAsFixed(2)} '
          '${cardW.toStringAsFixed(2)} ${bh.toStringAsFixed(2)} re f',
        );
      }
      if (layout.accentBarColorHex.isNotEmpty) {
        sb.writeln('${_rgbStr(layout.accentBarColorHex)} rg');
        sb.writeln(
          '${cardLeft.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} '
          '${cardW.toStringAsFixed(2)} 5.0 re f',
        );
      }
    }

    final List<({int z, void Function() draw})> layers = [];

    // 3. Vector Shapes & Custom QR/Barcode Elements
    for (final shapeEl in layout.customShapes) {
      if (!shapeEl.isVisible || shapeEl.w <= 0 || shapeEl.h <= 0) continue;
      if (shapeEl.shapeType == 'qr' || shapeEl.shapeType == 'barcode') {
        layers.add((
          z: shapeEl.zIndex,
          draw: () {
            _drawVectorQrOrBarcodeElement(
              sb,
              codeEl: shapeEl,
              cardLeft: cardLeft,
              cardBottom: cardBottom,
              cardH: cardH,
              item: item,
              schoolName: schoolName,
              runningYear: runningYear,
            );
          },
        ));
        continue;
      }

      layers.add((
        z: shapeEl.zIndex,
        draw: () {
          final double sx = cardLeft + shapeEl.x;
          final double sy = cardBottom + cardH - shapeEl.y - shapeEl.h;

          sb.writeln('q');
          if (shapeEl.rotation != 0) {
            final double cx = sx + shapeEl.w / 2.0;
            final double cy = sy + shapeEl.h / 2.0;
            final double rad = -shapeEl.rotation * math.pi / 180.0;
            final double cosA = math.cos(rad);
            final double sinA = math.sin(rad);
            sb.writeln(
              '1 0 0 1 ${cx.toStringAsFixed(2)} ${cy.toStringAsFixed(2)} cm '
              '${cosA.toStringAsFixed(4)} ${sinA.toStringAsFixed(4)} '
              '${(-sinA).toStringAsFixed(4)} ${cosA.toStringAsFixed(4)} 0 0 cm '
              '1 0 0 1 ${(-cx).toStringAsFixed(2)} ${(-cy).toStringAsFixed(2)} cm',
            );
          }

          final bool hasFill = shapeEl.colorHex.trim().isNotEmpty;
          final bool hasStroke = shapeEl.borderWidth > 0 && shapeEl.borderColorHex.trim().isNotEmpty;

          if (hasFill) {
            sb.writeln('${_rgbStr(shapeEl.colorHex)} rg');
          }
          if (hasStroke) {
            sb.writeln(
              '${_rgbStr(shapeEl.borderColorHex)} RG ${shapeEl.borderWidth.toStringAsFixed(2)} w',
            );
          }

          if (shapeEl.shapeType == 'circle') {
            _drawEllipsePath(sb, x: sx, y: sy, w: shapeEl.w, h: shapeEl.h);
          } else {
            final double r = (shapeEl.shapeType == 'pill' || shapeEl.shapeType == 'line') ? math.min(shapeEl.w, shapeEl.h) / 2.0 : shapeEl.borderRadius;
            _drawRoundedRectPath(
              sb,
              x: sx,
              y: sy,
              w: shapeEl.w,
              h: shapeEl.h,
              r: r,
            );
          }

          if (hasFill && hasStroke) {
            sb.writeln('B');
          } else if (hasFill) {
            sb.writeln('f');
          } else if (hasStroke) {
            sb.writeln('S');
          } else {
            sb.writeln('n');
          }
          sb.writeln('Q');
        },
      ));
    }

    void addImageElement(
      IdCardElement el,
      _PdfDecodedImageXObject? imgObj, {
      required bool isPhoto,
      required bool isLogo,
      required BoxFit fit,
    }) {
      if (!el.isVisible) return;
      if (!isPhoto && !isLogo && imgObj == null) return;

      layers.add((
        z: el.zIndex,
        draw: () {
          final double ex = cardLeft + el.x;
          final double ey = cardBottom + cardH - el.y - el.h;

          sb.writeln('q');
          if (el.rotation != 0) {
            final double cx = ex + el.w / 2.0;
            final double cy = ey + el.h / 2.0;
            final double rad = -el.rotation * math.pi / 180.0;
            final double cosA = math.cos(rad);
            final double sinA = math.sin(rad);
            sb.writeln(
              '1 0 0 1 ${cx.toStringAsFixed(2)} ${cy.toStringAsFixed(2)} cm '
              '${cosA.toStringAsFixed(4)} ${sinA.toStringAsFixed(4)} '
              '${(-sinA).toStringAsFixed(4)} ${cosA.toStringAsFixed(4)} 0 0 cm '
              '1 0 0 1 ${(-cx).toStringAsFixed(2)} ${(-cy).toStringAsFixed(2)} cm',
            );
          }

          if (imgObj != null) {
            sb.writeln('q');
            _drawRoundedRectPath(
              sb,
              x: ex,
              y: ey,
              w: el.w,
              h: el.h,
              r: el.borderRadius,
            );
            sb.writeln('W n');

            if (isPhoto) {
              sb.writeln('0.933 0.933 0.933 rg');
              sb.writeln(
                '${ex.toStringAsFixed(2)} ${ey.toStringAsFixed(2)} '
                '${el.w.toStringAsFixed(2)} ${el.h.toStringAsFixed(2)} re f',
              );
            }

            double drawW = el.w;
            double drawH = el.h;
            double drawX = ex;
            double drawY = ey;

            final double imgAspect = imgObj.width / math.max(1, imgObj.height).toDouble();
            final double boxAspect = el.w / math.max(1.0, el.h);

            if (fit == BoxFit.cover) {
              if (imgAspect > boxAspect) {
                drawH = el.h;
                drawW = el.h * imgAspect;
                drawX = ex - (drawW - el.w) / 2.0;
              } else {
                drawW = el.w;
                drawH = el.w / imgAspect;
                drawY = ey - (drawH - el.h) / 2.0;
              }
            } else if (fit == BoxFit.contain) {
              if (imgAspect > boxAspect) {
                drawW = el.w;
                drawH = el.w / imgAspect;
                drawY = ey + (el.h - drawH) / 2.0;
              } else {
                drawH = el.h;
                drawW = el.h * imgAspect;
                drawX = ex + (el.w - drawW) / 2.0;
              }
            }

            sb.writeln(
              '${drawW.toStringAsFixed(2)} 0 0 ${drawH.toStringAsFixed(2)} '
              '${drawX.toStringAsFixed(2)} ${drawY.toStringAsFixed(2)} cm /${imgObj.xObjectName} Do',
            );
            sb.writeln('Q');
          } else if (isPhoto) {
            _drawPersonPlaceholderVector(
              sb,
              x: ex,
              y: ey,
              w: el.w,
              h: el.h,
              borderRadius: el.borderRadius,
            );
          } else if (isLogo) {
            _drawShieldPlaceholderVector(
              sb,
              x: ex,
              y: ey,
              w: el.w,
              h: el.h,
            );
          }

          if (el.borderWidth > 0) {
            final double bw = el.borderWidth;
            final double inset = bw / 2.0;
            sb.writeln(
              '${_rgbStr(el.borderColorHex)} RG ${bw.toStringAsFixed(2)} w',
            );
            _drawRoundedRectPath(
              sb,
              x: ex + inset,
              y: ey + inset,
              w: math.max(1.0, el.w - bw),
              h: math.max(1.0, el.h - bw),
              r: math.max(0.0, el.borderRadius - inset),
            );
            sb.writeln('S');
          }
          sb.writeln('Q');
        },
      ));
    }

    void addTextElement(IdCardElement el, String rawText) {
      if (!el.isVisible || rawText.trim().isEmpty) return;

      layers.add((
        z: el.zIndex,
        draw: () {
          final double padX = el.bgColorHex.isNotEmpty ? 4.0 : 0.0;
          final double padY = el.bgColorHex.isNotEmpty ? 2.0 : 0.0;
          final double innerW = math.max(8.0, el.w - (padX * 2.0));

          final List<String> wrappedLines = wrapTextLines(
            rawText,
            innerW,
            el.fontSize,
            isBold: el.isBold,
          );

          final double lineH = el.fontSize * 1.2;
          final double totalTextH = wrappedLines.length * lineH;
          final double boxH = totalTextH + (padY * 2.0);
          final double ex = cardLeft + el.x;
          final double eyTop = cardBottom + cardH - el.y;

          sb.writeln('q');
          if (el.rotation != 0) {
            final double cx = ex + el.w / 2.0;
            final double cy = eyTop - (boxH / 2.0);
            final double rad = -el.rotation * math.pi / 180.0;
            final double cosA = math.cos(rad);
            final double sinA = math.sin(rad);
            sb.writeln(
              '1 0 0 1 ${cx.toStringAsFixed(2)} ${cy.toStringAsFixed(2)} cm '
              '${cosA.toStringAsFixed(4)} ${sinA.toStringAsFixed(4)} '
              '${(-sinA).toStringAsFixed(4)} ${cosA.toStringAsFixed(4)} 0 0 cm '
              '1 0 0 1 ${(-cx).toStringAsFixed(2)} ${(-cy).toStringAsFixed(2)} cm',
            );
          }

          if (el.bgColorHex.isNotEmpty) {
            sb.writeln('${_rgbStr(el.bgColorHex)} rg');
            _drawRoundedRectPath(
              sb,
              x: ex,
              y: eyTop - boxH,
              w: el.w,
              h: boxH,
              r: el.borderRadius > 0 ? el.borderRadius : 2.0,
            );
            sb.writeln('f');
          }

          final String fontKey = el.isBold && el.isItalic ? 'F4' : (el.isBold ? 'F2' : (el.isItalic ? 'F3' : 'F1'));
          sb.writeln('${_rgbStr(el.colorHex)} rg');

          for (int i = 0; i < wrappedLines.length; i++) {
            final String lineStr = wrappedLines[i];
            final String lnEsc = _esc(lineStr);
            final double exactW = measureHelveticaTextWidth(
              lineStr,
              el.fontSize,
              isBold: el.isBold,
            );
            double tx = ex + padX;
            if (el.textAlign == 'center') {
              tx = ex + padX + math.max(0.0, (innerW - exactW) / 2.0);
            } else if (el.textAlign == 'right') {
              tx = ex + padX + math.max(0.0, innerW - exactW);
            }
            final double ty = eyTop - padY - (el.fontSize * 0.86) - (i * lineH);
            sb.writeln(
              'BT /$fontKey ${el.fontSize.toStringAsFixed(2)} Tf '
              '${tx.toStringAsFixed(2)} ${ty.toStringAsFixed(2)} Td ($lnEsc) Tj ET',
            );
          }
          sb.writeln('Q');
        },
      ));
    }

    addImageElement(
      layout.schoolLogo,
      logoObj,
      isPhoto: false,
      isLogo: true,
      fit: BoxFit.contain,
    );
    addImageElement(
      layout.photo,
      avatarObj,
      isPhoto: true,
      isLogo: false,
      fit: BoxFit.cover,
    );

    if (layout.qrCode.isVisible) {
      final qrEl = layout.qrCode;
      layers.add((
        z: qrEl.zIndex,
        draw: () {
          _drawVectorQrOrBarcodeElement(
            sb,
            codeEl: qrEl,
            cardLeft: cardLeft,
            cardBottom: cardBottom,
            cardH: cardH,
            item: item,
            schoolName: schoolName,
            runningYear: runningYear,
          );
        },
      ));
    }

    addTextElement(layout.schoolName, schoolName.toUpperCase());
    addTextElement(layout.name, item.name.toUpperCase());
    addTextElement(layout.nisn, item.idNumber);
    addTextElement(layout.className, item.subLabel);

    for (final lbl in layout.customLabels) {
      final resolvedText = StudentIdCardPrintController.resolveDynamicCardText(
        lbl.label,
        item: item,
        schoolName: schoolName,
        runningYear: runningYear,
      );
      addTextElement(lbl, resolvedText);
    }

    for (final cImg in layout.customImages) {
      final imgObj = customImgObjs[cImg.imageUrl.trim()];
      if (imgObj != null) {
        addImageElement(
          cImg,
          imgObj,
          isPhoto: false,
          isLogo: false,
          fit: BoxFit.fill,
        );
      }
    }

    layers.sort((a, b) => a.z.compareTo(b.z));
    for (final layer in layers) {
      layer.draw();
    }

    sb.writeln('Q');

    sb.writeln('0.82 0.85 0.90 RG 0.45 w');
    sb.writeln(
      '${cardLeft.toStringAsFixed(2)} ${cardBottom.toStringAsFixed(2)} '
      '${cardW.toStringAsFixed(2)} ${cardH.toStringAsFixed(2)} re S',
    );
  }

  static Future<Uint8List> buildCardsPdf({
    required List<IdCardPrintItem> items,
    required IdCardTemplateModel templateData,
    required String schoolName,
    required String runningYear,
    required String? schoolLogoUrl,
    required bool printFront,
    required bool printBack,
    required bool printSideBySideFold,
    required double foldGap,
    required bool rotateVerticalFoldOnPrint,
    required String frontAlign,
    required String backAlign,
    required bool mirrorBackRowOrder,
    required void Function(int processedCount) onProgress,
  }) async {
    final paper = _paperDimensions(templateData.paperSize);
    final double pageW = paper.w;
    final double pageH = paper.h;
    const double margin = 16.0;
    const double gap = 12.0;

    final bool isVert = templateData.activeOrientation == 'vertical';
    final double cardW = isVert ? 153.0 : 244.0;
    final double cardH = isVert ? 244.0 : 153.0;

    final IdCardLayoutModel frontLayout = isVert ? templateData.verticalFront : templateData.horizontalFront;
    final IdCardLayoutModel backLayout = isVert ? templateData.verticalBack : templateData.horizontalBack;

    final Map<String, _PdfDecodedImageXObject> xObjectsByName = {};
    final Map<String, _PdfDecodedImageXObject> urlToDecodedObj = {};
    int imgCounter = 0;

    Future<_PdfDecodedImageXObject?> registerSharedImage(
      String? url, {
      int maxW = 360,
    }) async {
      final clean = StudentIdCardPrintController.normalizeValidImageUrl(url);
      if (clean == null) return null;
      if (urlToDecodedObj.containsKey(clean)) {
        return urlToDecodedObj[clean];
      }
      final xName = 'ImS${++imgCounter}';
      final decoded = await _fetchAndDecodeImageXObject(
        clean,
        xName,
        targetMaxWidth: maxW,
      );
      if (decoded != null) {
        xObjectsByName[xName] = decoded;
        urlToDecodedObj[clean] = decoded;
        return decoded;
      }
      return null;
    }

    final sharedResults = await Future.wait([
      registerSharedImage(schoolLogoUrl, maxW: 220),
      if (printFront) registerSharedImage(frontLayout.backgroundUrl, maxW: 480) else Future.value(null),
      if (printBack) registerSharedImage(backLayout.backgroundUrl, maxW: 480) else Future.value(null),
    ]);

    final _PdfDecodedImageXObject? logoObj = sharedResults[0];
    final _PdfDecodedImageXObject? frontBgObj = sharedResults[1];
    final _PdfDecodedImageXObject? backBgObj = sharedResults[2];

    final Map<String, _PdfDecodedImageXObject> customImgObjs = {};
    for (final cImg in [
      ...frontLayout.customImages,
      ...backLayout.customImages,
    ]) {
      final cleanCustomUrl = cImg.imageUrl.trim();
      if (cleanCustomUrl.isNotEmpty) {
        final obj = await registerSharedImage(cleanCustomUrl, maxW: 320);
        if (obj != null) customImgObjs[cleanCustomUrl] = obj;
      }
    }

    final bool needsAvatar = (printFront && frontLayout.photo.isVisible) || (printBack && backLayout.photo.isVisible);
    final Map<String, _PdfDecodedImageXObject> avatarObjByItemId = {};

    if (needsAvatar) {
      const int avatarChunkSize = 10;
      for (int i = 0; i < items.length; i += avatarChunkSize) {
        final slice = items.skip(i).take(avatarChunkSize).toList();
        await Future.wait(
          slice.map((it) async {
            if (it.imageUrl != null && it.imageUrl!.trim().isNotEmpty) {
              final obj = await registerSharedImage(it.imageUrl, maxW: 200);
              if (obj != null) {
                avatarObjByItemId[it.id] = obj;
              }
            }
          }),
        );
      }
    }

    double calcRowStartX(String align, int countInRow, {double? customUnitW}) {
      final double unitW = customUnitW ?? cardW;
      final double totalRowW = (countInRow * unitW) + (math.max(0, countInRow - 1) * gap);
      if (align == 'center') {
        return math.max(margin, (pageW - totalRowW) / 2.0);
      } else if (align == 'right') {
        return math.max(margin, pageW - margin - totalRowW);
      }
      return margin;
    }

    final List<String> pageStreams = [];
    int processed = 0;

    // =========================================================================
    // MODE 1: LIPAT PVC BERDAMPINGAN (Sisi Belakang di Samping Kanan Sisi Depan + Spasi Lipat)
    // - Untuk kartu Vertikal dengan `rotateVerticalFoldOnPrint == true`, masing-masing
    //   kartu Depan & Belakang (153x244) dirotasi 90° menjadi posisi mendatar (244x153)
    //   dan disusun berdampingan Kiri (Depan) - Spasi Lipat - Kanan (Belakang) persis
    //   seperti kartu Horizontal, sehingga 1 halaman A4 muat 5 siswa (Legal muat 6 siswa)!
    // =========================================================================
    if (printFront && printBack && printSideBySideFold) {
      final double safeFoldGap = foldGap.clamp(0.0, 40.0);

      if (isVert && rotateVerticalFoldOnPrint) {
        // Masing-masing kartu Vertikal (cardW=153, cardH=244) dirotasi 90° di kertas
        // sehingga menempati slot mendatar (slotW = cardH = 244, slotH = cardW = 153).
        // Sisi Depan di Kiri, Spasi Lipat di Tengah, Sisi Belakang di Samping Kanan:
        // Total lebar baris = 244 + safeFoldGap + 244, tinggi baris = 153 -> muat 5 siswa di A4!
        final double slotW = cardH; // 244.0 pt
        final double slotH = cardW; // 153.0 pt
        final double pairW = (slotW * 2.0) + safeFoldGap;
        final int pairsPerPage = (templateData.paperSize == 'Legal') ? 6 : 5;
        const double rowGap = 9.0;

        for (int i = 0; i < items.length; i += pairsPerPage) {
          final chunk = items.skip(i).take(pairsPerPage).toList();
          final sb = StringBuffer();

          for (int idx = 0; idx < chunk.length; idx++) {
            final double startX = calcRowStartX(frontAlign, 1, customUnitW: pairW);
            final double frontLeft = startX;
            final double backLeft = startX + slotW + safeFoldGap;
            final double foldCenter = startX + slotW + (safeFoldGap / 2.0);
            final double slotBottom = pageH - margin - ((idx + 1) * slotH) - (idx * rowGap);

            final item = chunk[idx];

            // 1. Sisi Depan (Kiri) - dirotasi 90° CCW ke dalam slot [frontLeft, slotBottom, 244, 153]
            sb.writeln('q');
            sb.writeln(
              '0 1 -1 0 ${(frontLeft + cardH).toStringAsFixed(2)} ${slotBottom.toStringAsFixed(2)} cm',
            );
            _drawSingleCardVector(
              sb,
              cardLeft: 0.0,
              cardBottom: 0.0,
              cardW: cardW,
              cardH: cardH,
              item: item,
              layout: frontLayout,
              schoolName: schoolName,
              runningYear: runningYear,
              bgObj: frontBgObj,
              logoObj: logoObj,
              avatarObj: avatarObjByItemId[item.id],
              customImgObjs: customImgObjs,
            );
            sb.writeln('Q');

            // 2. Sisi Belakang (Di Samping Kanan Sisi Depan) - dirotasi 90° ke dalam slot [backLeft, slotBottom, 244, 153]
            sb.writeln('q');
            if (mirrorBackRowOrder) {
              // Rotasi 90° CW agar saat kertas PVC dilipat di garis tengah, bagian atas Depan & Belakang bertemu searah
              sb.writeln(
                '0 -1 1 0 ${backLeft.toStringAsFixed(2)} ${(slotBottom + cardW).toStringAsFixed(2)} cm',
              );
            } else {
              // Rotasi 90° CCW (arah orientasi sama persis dengan Sisi Depan)
              sb.writeln(
                '0 1 -1 0 ${(backLeft + cardH).toStringAsFixed(2)} ${slotBottom.toStringAsFixed(2)} cm',
              );
            }
            _drawSingleCardVector(
              sb,
              cardLeft: 0.0,
              cardBottom: 0.0,
              cardW: cardW,
              cardH: cardH,
              item: item,
              layout: backLayout,
              schoolName: schoolName,
              runningYear: runningYear,
              bgObj: backBgObj,
              logoObj: logoObj,
              avatarObj: avatarObjByItemId[item.id],
              customImgObjs: customImgObjs,
            );
            sb.writeln('Q');

            // 3. Garis Lipat Tengah PVC tepat di tengah spasi lipatan antara Depan (Kiri) & Belakang (Kanan)
            _drawPvcFoldCenterGuide(
              sb,
              foldX: foldCenter,
              foldGap: safeFoldGap,
              cardBottom: slotBottom,
              cardH: slotH,
            );
          }

          pageStreams.add(sb.toString());
          processed += chunk.length;
          onProgress(processed);
          await Future.delayed(const Duration(milliseconds: 5));
        }
      } else {
        // Mode pasangan untuk kartu Horizontal (5 siswa/A4, 6 siswa/Legal) atau Vertikal tanpa rotasi (3 siswa/A4)
        final double pairW = (cardW * 2.0) + safeFoldGap;
        final int pairsPerPage = isVert ? 3 : ((templateData.paperSize == 'Legal') ? 6 : 5);
        final double rowGap = isVert ? 12.0 : 9.0;

        for (int i = 0; i < items.length; i += pairsPerPage) {
          final chunk = items.skip(i).take(pairsPerPage).toList();
          final sb = StringBuffer();

          for (int idx = 0; idx < chunk.length; idx++) {
            final double startX = calcRowStartX(frontAlign, 1, customUnitW: pairW);
            final double frontLeft = startX;
            final double backLeft = startX + cardW + safeFoldGap;
            final double foldCenter = startX + cardW + (safeFoldGap / 2.0);
            final double cardBottom = pageH - margin - ((idx + 1) * cardH) - (idx * rowGap);

            final item = chunk[idx];
            // Sisi Depan (Kiri)
            _drawSingleCardVector(
              sb,
              cardLeft: frontLeft,
              cardBottom: cardBottom,
              cardW: cardW,
              cardH: cardH,
              item: item,
              layout: frontLayout,
              schoolName: schoolName,
              runningYear: runningYear,
              bgObj: frontBgObj,
              logoObj: logoObj,
              avatarObj: avatarObjByItemId[item.id],
              customImgObjs: customImgObjs,
            );
            // Sisi Belakang (Kanan - dengan spasi safeFoldGap dari Sisi Depan)
            _drawSingleCardVector(
              sb,
              cardLeft: backLeft,
              cardBottom: cardBottom,
              cardW: cardW,
              cardH: cardH,
              item: item,
              layout: backLayout,
              schoolName: schoolName,
              runningYear: runningYear,
              bgObj: backBgObj,
              logoObj: logoObj,
              avatarObj: avatarObjByItemId[item.id],
              customImgObjs: customImgObjs,
            );
            // Garis Lipat Tengah PVC tepat di tengah spasi lipatan
            _drawPvcFoldCenterGuide(
              sb,
              foldX: foldCenter,
              foldGap: safeFoldGap,
              cardBottom: cardBottom,
              cardH: cardH,
            );
          }

          pageStreams.add(sb.toString());
          processed += chunk.length;
          onProgress(processed);
          await Future.delayed(const Duration(milliseconds: 5));
        }
      }
    } else {
      // =======================================================================
      // MODE 2: HALAMAN TERPISAH (BOLAK-BALIK / DUPLEX) ATAU SATU SISI SAJA
      // =======================================================================
      final int colsPerRow = isVert ? 3 : 2;
      final int cardsPerPage = isVert ? 9 : ((templateData.paperSize == 'F4' || templateData.paperSize == 'Legal') ? 10 : 8);

      for (int i = 0; i < items.length; i += cardsPerPage) {
        final chunk = items.skip(i).take(cardsPerPage).toList();

        if (printFront) {
          final sb = StringBuffer();
          for (int idx = 0; idx < chunk.length; idx++) {
            final int row = idx ~/ colsPerRow;
            final int col = idx % colsPerRow;
            final int countInThisRow = math.min(colsPerRow, chunk.length - (row * colsPerRow));
            final double startX = calcRowStartX(frontAlign, countInThisRow);
            final double cardLeft = startX + col * (cardW + gap);
            final double cardBottom = pageH - margin - ((row + 1) * cardH) - (row * gap);

            final item = chunk[idx];
            _drawSingleCardVector(
              sb,
              cardLeft: cardLeft,
              cardBottom: cardBottom,
              cardW: cardW,
              cardH: cardH,
              item: item,
              layout: frontLayout,
              schoolName: schoolName,
              runningYear: runningYear,
              bgObj: frontBgObj,
              logoObj: logoObj,
              avatarObj: avatarObjByItemId[item.id],
              customImgObjs: customImgObjs,
            );
          }
          pageStreams.add(sb.toString());
        }

        if (printBack) {
          final sb = StringBuffer();
          List<IdCardPrintItem> orderedBack = chunk;
          if (printFront && mirrorBackRowOrder && chunk.length > 1) {
            orderedBack = [];
            for (int r = 0; r < chunk.length; r += colsPerRow) {
              final rowSlice = chunk.skip(r).take(colsPerRow).toList();
              orderedBack.addAll(rowSlice.reversed);
            }
          }

          for (int idx = 0; idx < orderedBack.length; idx++) {
            final int row = idx ~/ colsPerRow;
            final int col = idx % colsPerRow;
            final int countInThisRow = math.min(colsPerRow, orderedBack.length - (row * colsPerRow));
            final double startX = calcRowStartX(backAlign, countInThisRow);
            final double cardLeft = startX + col * (cardW + gap);
            final double cardBottom = pageH - margin - ((row + 1) * cardH) - (row * gap);

            final item = orderedBack[idx];
            _drawSingleCardVector(
              sb,
              cardLeft: cardLeft,
              cardBottom: cardBottom,
              cardW: cardW,
              cardH: cardH,
              item: item,
              layout: backLayout,
              schoolName: schoolName,
              runningYear: runningYear,
              bgObj: backBgObj,
              logoObj: logoObj,
              avatarObj: avatarObjByItemId[item.id],
              customImgObjs: customImgObjs,
            );
          }
          pageStreams.add(sb.toString());
        }

        processed += chunk.length;
        onProgress(processed);
        await Future.delayed(const Duration(milliseconds: 5));
      }
    }

    if (pageStreams.isEmpty) {
      pageStreams.add('');
    }

    return _assemblePdfDocument(
      pageW: pageW,
      pageH: pageH,
      pageStreams: pageStreams,
      xObjects: xObjectsByName,
    );
  }

  static Uint8List _assemblePdfDocument({
    required double pageW,
    required double pageH,
    required List<String> pageStreams,
    required Map<String, _PdfDecodedImageXObject> xObjects,
  }) {
    final List<String> objects = [];
    int addObj(String body) {
      objects.add(body);
      return objects.length;
    }

    addObj('<< /Type /Catalog /Pages 2 0 R >>');
    addObj('');
    final int f1Obj = addObj(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    );
    final int f2Obj = addObj(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    );
    final int f3Obj = addObj(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Oblique /Encoding /WinAnsiEncoding >>',
    );
    final int f4Obj = addObj(
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-BoldOblique /Encoding /WinAnsiEncoding >>',
    );

    final Map<String, int> xObjIds = {};
    xObjects.forEach((name, img) {
      int? smaskId;
      if (img.alphaHexStreamData != null && img.alphaHexStreamData!.isNotEmpty) {
        final alphaLen = ascii.encode(img.alphaHexStreamData!).length;
        smaskId = addObj(
          '<< /Type /XObject /Subtype /Image /Width ${img.width} /Height ${img.height} '
          '/ColorSpace /DeviceGray /BitsPerComponent 8 /Filter /ASCIIHexDecode /Length $alphaLen >>\n'
          'stream\n${img.alphaHexStreamData!}\nendstream',
        );
      }

      final streamLen = ascii.encode(img.asciiStreamData).length;
      final String smaskEntry = smaskId != null ? ' /SMask $smaskId 0 R' : '';
      final int objId = addObj(
        '<< /Type /XObject /Subtype /Image /Width ${img.width} /Height ${img.height} '
        '/ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter ${img.filterName}$smaskEntry /Length $streamLen >>\n'
        'stream\n${img.asciiStreamData}\nendstream',
      );
      xObjIds[name] = objId;
    });

    final StringBuffer xObjDict = StringBuffer('<< ');
    xObjIds.forEach((name, id) {
      xObjDict.write('/$name $id 0 R ');
    });
    xObjDict.write('>>');

    final String resourcesDict =
        '<< /Font << /F1 $f1Obj 0 R /F2 $f2Obj 0 R /F3 $f3Obj 0 R /F4 $f4Obj 0 R >> '
        '/XObject ${xObjDict.toString()} >>';

    final List<int> pageObjIds = [];
    for (final content in pageStreams) {
      final int streamBytesLen = ascii.encode(content).length;
      final int contentObjId = addObj(
        '<< /Length $streamBytesLen >>\nstream\n$content\nendstream',
      );
      final int pageObjId = addObj(
        '<< /Type /Page /Parent 2 0 R '
        '/MediaBox [0 0 ${pageW.toStringAsFixed(2)} ${pageH.toStringAsFixed(2)}] '
        '/Resources $resourcesDict /Contents $contentObjId 0 R >>',
      );
      pageObjIds.add(pageObjId);
    }

    final String kidsStr = pageObjIds.map((id) => '$id 0 R').join(' ');
    objects[1] = '<< /Type /Pages /Kids [$kidsStr] /Count ${pageObjIds.length} >>';

    final StringBuffer pdf = StringBuffer();
    pdf.write('%PDF-1.4\n');
    final List<int> offsets = [0];

    for (int i = 0; i < objects.length; i++) {
      offsets.add(pdf.length);
      pdf.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
    }

    final int xrefOffset = pdf.length;
    pdf.write('xref\n0 ${objects.length + 1}\n');
    pdf.write('0000000000 65535 f \n');
    for (int i = 1; i <= objects.length; i++) {
      pdf.write('${offsets[i].toString().padLeft(10, '0')} 00000 n \n');
    }
    pdf.write(
      'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
      'startxref\n$xrefOffset\n%%EOF\n',
    );

    return Uint8List.fromList(ascii.encode(pdf.toString()));
  }
}
