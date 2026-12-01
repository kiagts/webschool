import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/student/student_point_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

/// Controller khusus untuk Halaman Form Pemberian & Edit Poin Siswa (`StudentPointFormScreen`).
///
/// Dirancang agar dapat dipanggil dari halaman mana pun (Sidebar / Daftar Poin Siswa,
/// Rekap Absensi Harian, Rekap Kegiatan Kustom, maupun Perizinan Siswa).
/// Mendukung:
/// - **Arah Poin (`selectedDirection`)**: `StudentPointDirection.positive` (`+` Reward/Prestasi) atau
///   `StudentPointDirection.negative` (`-` Sanksi/Pelanggaran)
/// - **Tipe Poin (`selectedType`)**: Enum dinamis `StudentPointType` (`achievement`, `sanction`,
///   `attendance`, `academic`, `extracurricular`, `competition`, `custom`)
/// - **Preset Cepat** untuk Prestasi & Sanksi populer beserta pengisian otomatis nominal poin & judul
/// - **Pemilihan Multi-Siswa Lintas Kelas** dengan pencarian pintar, filter kelas, & **Scan Barcode/QR Kartu Siswa**
/// - **Mode Edit** jika `existingPointRecord != null`.
class StudentPointFormController extends GetxController {
  final BuildContext context;
  final StudentPointDirection initialDirection;
  final StudentPointType? initialType;
  final String? initialClassId;
  final DateTime? initialDate;
  final String? preselectedStudentId;
  final StudentPointModel? existingPointRecord;

  StudentPointFormController({
    required this.context,
    this.initialDirection = StudentPointDirection.positive,
    this.initialType,
    this.initialClassId,
    this.initialDate,
    this.preselectedStudentId,
    this.existingPointRecord,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();
  final UserController userController = Get.find<UserController>();

  bool get isEditMode => existingPointRecord != null;

  final isLoading = true.obs;
  final isFetchingStudents = false.obs;
  final isSaving = false.obs;

  /// Arah poin: `positive` (`+`) atau `negative` (`-`)
  final selectedDirection = StudentPointDirection.positive.obs;

  /// Tipe sumber poin dinamis (`StudentPointType`)
  final selectedType = StudentPointType.achievement.obs;

  /// Sub-tipe poin (`StudentPointSubType`)
  final selectedSubType = StudentPointSubType.manualAchievement.obs;

  /// Tanggal pencatatan poin
  final selectedDate = DateTime.now().obs;

  final titleController = TextEditingController();
  final pointsController = TextEditingController(text: '15.0');
  final reasonController = TextEditingController();

  // --- DAFTAR KELAS & SISWA AKTIF LINTAS KELAS ---
  final allClasses = <ClassroomModel>[];
  final classNamesById = <String, String>{};
  final availableClasses = RxList<ClassroomModel>([]);
  final selectedClass = Rxn<ClassroomModel>(); // null = Semua Kelas

  final allActiveStudents = <StudentAdmissionModel>[];
  final studentByIdMap = <String, StudentAdmissionModel>{};
  final classStudents = RxList<StudentAdmissionModel>([]);
  final filteredStudents = RxList<StudentAdmissionModel>([]);

  /// Key preset cepat yang sedang dipilih agar UI & deskripsi selalu sinkron saat berganti preset
  final selectedPresetKey = RxnString();

  /// Smart Lazy Load reaktif pada daftar pemilih siswa agar tidak lag saat ribuan siswa
  static const int _studentPageStep = 40;
  final visibleStudentLimit = 40.obs;
  final displayedFilteredStudents = RxList<StudentAdmissionModel>([]);

  final selectedStudentIds = <String>[].obs;
  final selectedStudentNamesMap = <String, String>{}.obs;
  final selectedStudentClassesMap = <String, String>{}.obs;
  final studentSearchController = TextEditingController();

  // --- FITUR PEMINDAI BARCODE / QR ID SISWA ---
  final isBarcodeScannerOpen = false.obs;
  final isCameraScanMode = true.obs;
  final useFrontCamera = false.obs;
  MobileScannerController? barcodeCameraController;
  final externalBarcodeController = TextEditingController();
  final externalBarcodeFocus = FocusNode();
  final AudioPlayer _audioPlayer = AudioPlayer();
  String _lastScannedCode = '';
  DateTime? _lastScannedTime;

  String? get _currentUserId => userController.userData.value?.id;
  String get _currentUserName => userController.userData.value?.name ?? AppHelper.translate('officer');

  /// Preset Cepat untuk Pemberian Poin Positif (`+`)
  static const List<Map<String, dynamic>> positivePresets = [
    {
      'labelKey': 'preset_achievement_contest_winner',
      'descKey': 'preset_achievement_contest_winner_desc',
      'points': 50.0,
      'type': StudentPointType.competition,
      'subType': StudentPointSubType.competitionWinner,
    },
    {
      'labelKey': 'preset_achievement_active_officer',
      'descKey': 'preset_achievement_active_officer_desc',
      'points': 15.0,
      'type': StudentPointType.extracurricular,
      'subType': StudentPointSubType.extracurricularActive,
    },
    {
      'labelKey': 'preset_achievement_tahfidz_progress',
      'descKey': 'preset_achievement_tahfidz_progress_desc',
      'points': 20.0,
      'type': StudentPointType.academic,
      'subType': StudentPointSubType.academicExcellence,
    },
    {
      'labelKey': 'preset_achievement_good_conduct',
      'descKey': 'preset_achievement_good_conduct_desc',
      'points': 10.0,
      'type': StudentPointType.achievement,
      'subType': StudentPointSubType.manualAchievement,
    },
  ];

  /// Preset Cepat untuk Pemberian Poin Negatif (`-`)
  static const List<Map<String, dynamic>> negativePresets = [
    {
      'labelKey': 'preset_sanction_incomplete_uniform',
      'descKey': 'preset_sanction_incomplete_uniform_desc',
      'points': 5.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
    {
      'labelKey': 'preset_sanction_leaving_school_area',
      'descKey': 'preset_sanction_leaving_school_area_desc',
      'points': 15.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
    {
      'labelKey': 'preset_sanction_disrupting_class',
      'descKey': 'preset_sanction_disrupting_class_desc',
      'points': 10.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
    {
      'labelKey': 'preset_sanction_heavy_violation',
      'descKey': 'preset_sanction_heavy_violation_desc',
      'points': 25.0,
      'type': StudentPointType.sanction,
      'subType': StudentPointSubType.manualSanction,
    },
  ];

  List<StudentAdmissionModel> get visibleFilteredStudents => displayedFilteredStudents;

  bool get hasMoreStudentsToShow => filteredStudents.length > displayedFilteredStudents.length;

  void _syncDisplayedStudents() {
    final total = filteredStudents.length;
    final limit = visibleStudentLimit.value;
    if (total <= limit) {
      displayedFilteredStudents.assignAll(filteredStudents);
    } else {
      displayedFilteredStudents.assignAll(filteredStudents.sublist(0, limit));
    }
  }

  void loadMoreStudentsInPicker() {
    if (filteredStudents.length > visibleStudentLimit.value) {
      visibleStudentLimit.value = (visibleStudentLimit.value + _studentPageStep).clamp(0, filteredStudents.length + _studentPageStep);
      _syncDisplayedStudents();
    }
  }

  @override
  void onInit() {
    super.onInit();
    _audioPlayer.setReleaseMode(ReleaseMode.stop);

    selectedDirection.value = initialDirection;
    selectedType.value = initialType ?? (initialDirection == StudentPointDirection.positive ? StudentPointType.achievement : StudentPointType.sanction);
    selectedSubType.value = initialDirection == StudentPointDirection.positive ? StudentPointSubType.manualAchievement : StudentPointSubType.manualSanction;
    pointsController.text = initialDirection == StudentPointDirection.positive ? '15.0' : '10.0';

    if (initialDate != null) {
      selectedDate.value = DateTime(
        initialDate!.year,
        initialDate!.month,
        initialDate!.day,
      );
    }

    if (existingPointRecord != null) {
      _populateFromExisting(existingPointRecord!);
    }

    _initializeData();
  }

  @override
  void onClose() {
    barcodeCameraController?.dispose();
    _audioPlayer.dispose();
    super.onClose();
  }

  void _populateFromExisting(StudentPointModel rec) {
    selectedDirection.value = rec.direction;
    selectedType.value = rec.type;
    selectedSubType.value = rec.subType;
    selectedDate.value = rec.date.toDate();
    titleController.text = rec.title;
    pointsController.text = rec.points.toStringAsFixed(1);
    reasonController.text = rec.reason;
    selectedStudentIds.assignAll([rec.studentId]);
    selectedStudentNamesMap[rec.studentId] = rec.studentName;
    selectedStudentClassesMap[rec.studentId] = rec.className;
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    try {
      await _fetchClasses();
      if (initialClassId != null && initialClassId!.trim().isNotEmpty && !isEditMode) {
        selectedClass.value = availableClasses.firstWhereOrNull(
          (c) => c.id == initialClassId,
        );
      } else if (isEditMode && existingPointRecord != null) {
        selectedClass.value = availableClasses.firstWhereOrNull(
          (c) => c.id == existingPointRecord!.classroomId,
        );
      }
      await fetchAllActiveStudents();
    } catch (e) {
      debugPrint("Error initializing StudentPointFormController: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchClasses() async {
    try {
      final classrooms = await AcademyService.getClassroom();
      classrooms.sort((a, b) => (a.name ?? '').compareTo(b.name ?? ''));
      allClasses
        ..clear()
        ..addAll(classrooms);
      classNamesById.clear();
      for (final c in classrooms) {
        if (c.id != null && c.id!.isNotEmpty) {
          classNamesById[c.id!] = c.name ?? '-';
        }
      }
      availableClasses.assignAll(classrooms);
    } catch (e) {
      debugPrint("Error fetching classes for student point form: $e");
    }
  }

  Future<void> fetchAllActiveStudents() async {
    isFetchingStudents.value = true;
    try {
      final runningYear = settingController.schoolSetting.value?.runningYear ?? '';
      final QuerySnapshot snap;
      if (runningYear.isNotEmpty) {
        snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: runningYear).where('admission_status', isEqualTo: 'active').get();
      } else {
        snap = await dbRefs.studentAdmissionRef.where('admission_status', isEqualTo: 'active').get();
      }

      final list = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).where((s) => s.userId != null && s.userId!.trim().isNotEmpty).toList()
        ..sort(
          (a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()),
        );

      allActiveStudents
        ..clear()
        ..addAll(list);
      studentByIdMap.clear();
      for (final st in list) {
        final uid = st.userId!.trim();
        studentByIdMap[uid] = st;
      }

      _rebuildEligibleStudentsList();

      if (preselectedStudentId != null && !isEditMode) {
        final found = studentByIdMap[preselectedStudentId!.trim()];
        if (found != null && found.userId != null) {
          final uid = found.userId!.trim();
          selectedStudentIds.assignAll([uid]);
          selectedStudentNamesMap[uid] = found.name ?? AppHelper.translate('students');
          selectedStudentClassesMap[uid] = resolveStudentClassName(found);
        }
      }
    } catch (e) {
      debugPrint("Error fetching active students for point form: $e");
    } finally {
      isFetchingStudents.value = false;
    }
  }

  String resolveStudentClassName(StudentAdmissionModel st) {
    final direct = (st.className ?? '').trim();
    if (direct.isNotEmpty && direct != '-') return direct;
    final clsId = (st.classroomId ?? '').trim();
    if (clsId.isNotEmpty && classNamesById.containsKey(clsId)) {
      return classNamesById[clsId]!;
    }
    return '-';
  }

  void changeClass(ClassroomModel? newClass) {
    if (isEditMode) return;
    selectedClass.value = newClass;
    _rebuildEligibleStudentsList();
  }

  void _rebuildEligibleStudentsList() {
    final clsFilter = selectedClass.value?.id;
    final eligible = allActiveStudents.where((st) {
      final stClassId = (st.classroomId ?? '').trim();
      if (clsFilter != null && clsFilter.isNotEmpty && stClassId != clsFilter) {
        return false;
      }
      return true;
    }).toList();

    classStudents.assignAll(eligible);
    searchStudents(studentSearchController.text);
  }

  void searchStudents(String query) {
    visibleStudentLimit.value = _studentPageStep;
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      filteredStudents.assignAll(classStudents);
    } else {
      filteredStudents.assignAll(
        classStudents.where((s) {
          final name = (s.name ?? '').toLowerCase();
          final uid = (s.userId ?? '').trim().toLowerCase();
          final clsName = resolveStudentClassName(s).toLowerCase();
          return name.contains(q) || uid.contains(q) || clsName.contains(q);
        }).toList(),
      );
    }
    _syncDisplayedStudents();
  }

  void setDirection(StudentPointDirection dir) {
    selectedDirection.value = dir;
    selectedPresetKey.value = null;
    if (dir == StudentPointDirection.positive) {
      if (selectedType.value == StudentPointType.sanction) {
        selectedType.value = StudentPointType.achievement;
      }
      selectedSubType.value = StudentPointSubType.manualAchievement;
      if (pointsController.text.trim() == '10.0') {
        pointsController.text = '15.0';
      }
    } else {
      if (selectedType.value == StudentPointType.achievement || selectedType.value == StudentPointType.competition) {
        selectedType.value = StudentPointType.sanction;
      }
      selectedSubType.value = StudentPointSubType.manualSanction;
      if (pointsController.text.trim() == '15.0') {
        pointsController.text = '10.0';
      }
    }
  }

  void setPointType(StudentPointType type) {
    selectedType.value = type;
    if (type == StudentPointType.competition) {
      selectedSubType.value = StudentPointSubType.competitionWinner;
    } else if (type == StudentPointType.academic) {
      selectedSubType.value = StudentPointSubType.academicExcellence;
    } else if (type == StudentPointType.extracurricular) {
      selectedSubType.value = StudentPointSubType.extracurricularActive;
    } else if (selectedDirection.value == StudentPointDirection.positive) {
      selectedSubType.value = StudentPointSubType.manualAchievement;
    } else {
      selectedSubType.value = StudentPointSubType.manualSanction;
    }
  }

  /// Menerapkan Preset Cepat dan selalu memperbarui Judul, Poin, serta Deskripsi/Alasan
  /// saat berpindah dari satu preset ke preset lainnya.
  void applyPreset(Map<String, dynamic> preset) {
    final labelKey = preset['labelKey'] as String;
    final descKey = (preset['descKey'] as String?) ?? labelKey;
    final label = AppHelper.translate(labelKey);
    final rawDesc = AppHelper.translate(descKey);
    final resolvedDesc = (rawDesc.trim().isNotEmpty && rawDesc != descKey) ? rawDesc : label;

    final pts = (preset['points'] as num).toDouble();
    final presetType = preset['type'] as StudentPointType;
    final presetSubType = preset['subType'] as StudentPointSubType;

    selectedPresetKey.value = labelKey;
    selectedType.value = presetType;
    selectedSubType.value = presetSubType;
    titleController.text = label;
    pointsController.text = pts.toStringAsFixed(1);
    reasonController.text = resolvedDesc;
  }

  void setDate(DateTime picked) {
    selectedDate.value = DateTime(picked.year, picked.month, picked.day);
  }

  // ===========================================================================
  // BARCODE / QR SCANNER UNTUK MEMILIH SISWA DENGAN CEPAT
  // ===========================================================================

  void toggleBarcodeScanner() {
    if (isBarcodeScannerOpen.value) {
      closeBarcodeScanner();
    } else {
      openBarcodeScanner();
    }
  }

  void openBarcodeScanner() {
    barcodeCameraController?.dispose();
    barcodeCameraController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      facing: useFrontCamera.value ? CameraFacing.front : CameraFacing.back,
    );
    isBarcodeScannerOpen.value = true;
    if (!isCameraScanMode.value) {
      Future.delayed(
        const Duration(milliseconds: 180),
        () => externalBarcodeFocus.requestFocus(),
      );
    }
  }

  void closeBarcodeScanner() {
    isBarcodeScannerOpen.value = false;
    externalBarcodeFocus.unfocus();
    try {
      barcodeCameraController?.stop();
      barcodeCameraController?.dispose();
      barcodeCameraController = null;
    } catch (_) {}
  }

  void switchScannerHardwareMode(bool useCamera) {
    isCameraScanMode.value = useCamera;
    if (!useCamera) {
      Future.delayed(
        const Duration(milliseconds: 150),
        () => externalBarcodeFocus.requestFocus(),
      );
    } else {
      externalBarcodeFocus.unfocus();
    }
  }

  void switchScannerCameraFacing() {
    useFrontCamera.value = !useFrontCamera.value;
    barcodeCameraController?.switchCamera();
  }

  Future<void> _playBeep({bool isSuccess = true}) async {
    try {
      await _audioPlayer.stop();
      final sourcePath = isSuccess ? 'audio/success_beep.mp3' : 'audio/error_beep.mp3';
      await _audioPlayer.play(AssetSource(sourcePath));
    } catch (_) {}
  }

  void processStudentBarcode(String rawCode) {
    final cleaned = rawCode.trim();
    if (cleaned.isEmpty) return;

    final now = DateTime.now();
    if (_lastScannedCode == cleaned && _lastScannedTime != null) {
      if (now.difference(_lastScannedTime!).inMilliseconds < 1800) return;
    }
    _lastScannedCode = cleaned;
    _lastScannedTime = now;

    if (!isCameraScanMode.value) {
      externalBarcodeController.clear();
      externalBarcodeFocus.requestFocus();
    }

    final matched = allActiveStudents.firstWhereOrNull((st) {
      final uid = (st.userId ?? '').trim();
      return uid == cleaned;
    });

    if (matched == null || (matched.userId ?? '').trim().isEmpty) {
      _playBeep(isSuccess: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.error(
          context,
          AppHelper.translate(
            'student_not_found_by_barcode_id',
            args: [cleaned],
          ),
        );
      }
      return;
    }

    final uid = matched.userId!.trim();
    final stName = matched.name ?? AppHelper.translate('students');
    final stClass = resolveStudentClassName(matched);

    if (isEditMode) {
      selectedStudentIds.assignAll([uid]);
      selectedStudentNamesMap
        ..clear()
        ..[uid] = stName;
      selectedStudentClassesMap
        ..clear()
        ..[uid] = stClass;
      _playBeep(isSuccess: true);
      return;
    }

    if (selectedStudentIds.contains(uid)) {
      _playBeep(isSuccess: false);
      if (context.mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        AppSnackbar.warning(
          context,
          AppHelper.translate('student_already_selected_in_list', args: [stName]),
        );
      }
      return;
    }

    selectedStudentIds.add(uid);
    selectedStudentNamesMap[uid] = stName;
    selectedStudentClassesMap[uid] = stClass;
    _playBeep(isSuccess: true);

    if (context.mounted) {
      ScaffoldMessenger.of(context).clearSnackBars();
      AppSnackbar.success(
        context,
        AppHelper.translate('student_added_via_barcode', args: [stName, stClass]),
      );
    }
  }

  void toggleStudentSelection(StudentAdmissionModel student) {
    final uid = student.userId?.trim();
    if (uid == null || uid.isEmpty) return;

    final stName = student.name ?? AppHelper.translate('students');
    final stClass = resolveStudentClassName(student);

    if (selectedStudentIds.contains(uid) && !isEditMode) {
      selectedStudentIds.remove(uid);
      selectedStudentNamesMap.remove(uid);
      selectedStudentClassesMap.remove(uid);
      return;
    }

    if (isEditMode) {
      selectedStudentIds.assignAll([uid]);
      selectedStudentNamesMap
        ..clear()
        ..[uid] = stName;
      selectedStudentClassesMap
        ..clear()
        ..[uid] = stClass;
      return;
    }

    selectedStudentIds.add(uid);
    selectedStudentNamesMap[uid] = stName;
    selectedStudentClassesMap[uid] = stClass;
  }

  void removeSelectedStudent(String uid) {
    if (isEditMode) return;
    selectedStudentIds.remove(uid);
    selectedStudentNamesMap.remove(uid);
    selectedStudentClassesMap.remove(uid);
  }

  void selectAllFilteredStudents() {
    if (isEditMode) return;
    for (final s in filteredStudents) {
      final uid = s.userId?.trim();
      if (uid != null && uid.isNotEmpty) {
        if (!selectedStudentIds.contains(uid)) {
          selectedStudentIds.add(uid);
        }
        selectedStudentNamesMap[uid] = s.name ?? AppHelper.translate('students');
        selectedStudentClassesMap[uid] = resolveStudentClassName(s);
      }
    }
  }

  void clearSelectedStudents() {
    if (isEditMode) return;
    selectedStudentIds.clear();
    selectedStudentNamesMap.clear();
    selectedStudentClassesMap.clear();
  }

  Future<bool> savePointRecord() async {
    if (selectedStudentIds.isEmpty) {
      AppSnackbar.error(
        context,
        AppHelper.translate('select_at_least_one_student_for_point'),
      );
      return false;
    }

    final double pts =
        double.tryParse(
          pointsController.text.trim().replaceAll(',', '.'),
        ) ??
        0.0;
    if (pts <= 0) {
      AppSnackbar.error(
        context,
        AppHelper.translate('point_amount_must_be_greater_than_zero'),
      );
      return false;
    }

    final String titleText = titleController.text.trim().isNotEmpty ? titleController.text.trim() : selectedType.value.label;
    final String reasonText = reasonController.text.trim().isNotEmpty ? reasonController.text.trim() : titleText;

    isSaving.value = true;
    try {
      final officerId = _currentUserId ?? 'sys';
      final officerName = _currentUserName;
      final dateOnly = DateTime(
        selectedDate.value.year,
        selectedDate.value.month,
        selectedDate.value.day,
        12,
        0,
      );
      final dateKey = DateFormat('dd-MM-yyyy').format(dateOnly);
      final nowTs = Timestamp.now();

      WriteBatch batch = FirebaseFirestore.instance.batch();
      int ops = 0;

      for (final studentId in selectedStudentIds) {
        final admission = studentByIdMap[studentId];
        final studentName = selectedStudentNamesMap[studentId] ?? admission?.name ?? existingPointRecord?.studentName ?? AppHelper.translate('students');

        final resolvedClassId = (admission?.classroomId ?? existingPointRecord?.classroomId ?? selectedClass.value?.id ?? '').trim();
        final resolvedClassName = admission != null ? resolveStudentClassName(admission) : (selectedStudentClassesMap[studentId] ?? existingPointRecord?.className ?? selectedClass.value?.name ?? '-');

        DocumentReference docRef;
        Timestamp createdAt = nowTs;

        if (isEditMode && existingPointRecord != null && existingPointRecord!.studentId == studentId) {
          docRef = dbRefs.studentPointsRef.doc(existingPointRecord!.id);
          createdAt = existingPointRecord!.createdAt ?? nowTs;
        } else {
          docRef = dbRefs.studentPointsRef.doc();
        }

        final model = StudentPointModel(
          id: docRef.id,
          studentId: studentId,
          studentName: studentName,
          nisn: existingPointRecord?.nisn,
          classroomId: resolvedClassId,
          className: resolvedClassName,
          direction: selectedDirection.value,
          type: selectedType.value,
          subType: selectedSubType.value,
          referenceId: existingPointRecord?.referenceId,
          title: titleText,
          reason: reasonText,
          points: pts,
          date: Timestamp.fromDate(dateOnly),
          dateKey: dateKey,
          metadata: existingPointRecord?.metadata,
          recordedById: officerId,
          recordedByName: officerName,
          createdAt: createdAt,
          updatedAt: nowTs,
        );

        batch.set(
          docRef,
          model.toFirestore(exceptNull: true),
          SetOptions(merge: true),
        );
        ops++;
        if (ops >= 400) {
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          ops = 0;
        }
      }

      if (ops > 0) {
        await batch.commit();
      }

      if (context.mounted) {
        AppSnackbar.success(
          context,
          AppHelper.translate('manual_point_saved_success'),
        );
      }
      return true;
    } catch (e) {
      debugPrint("Error saving student point record: $e");
      if (context.mounted) {
        AppSnackbar.error(
          context,
          "${AppHelper.translate('failed_to_save_changes')}: $e",
        );
      }
      return false;
    } finally {
      isSaving.value = false;
    }
  }
}
