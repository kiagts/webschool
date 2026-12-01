import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class StudentPromotionController extends GetxController {
  final BuildContext context;
  StudentPromotionController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController setting = Get.find();

  // Dropdown Data
  final runningYears = <String>[].obs;

  // Source (Asal)
  final sourceRunningYear = Rxn<String>();
  final sourceClassroom = Rxn<ClassroomModel>();

  // Target (Tujuan Global)
  final targetRunningYear = Rxn<String>();
  final targetClassroom = Rxn<ClassroomModel>();

  // Target Individu
  final individualTargets = <String, ClassroomModel>{}.obs;

  // Students List & Search
  final sourceStudents = RxList<StudentAdmissionModel>([]);
  final selectedAdmissions = <String>[].obs;
  final searchQuery = ''.obs;

  // Data Validasi (Di-fetch di background)
  final targetYearAdmissions = <String, List<StudentAdmissionModel>>{}.obs;
  final isCheckingTarget = RxBool(false);

  // Daftar Siswa di Kelas Target (Untuk tampilan panel kanan di layar desktop)
  final targetClassStudents = <StudentAdmissionModel>[].obs;
  final isLoadingTarget = RxBool(false);

  // States
  final isLoading = RxBool(false);
  final isPromoting = RxBool(false);

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();
    _setDefaultYears();

    // Listener Perubahan Source
    ever(sourceRunningYear, (_) {
      sourceClassroom.value = null;
      fetchSourceStudents();
    });
    ever(sourceClassroom, (_) => fetchSourceStudents());

    // Listener Perubahan Target
    ever(targetRunningYear, (_) {
      targetClassroom.value = null;
      individualTargets.clear();
      selectedAdmissions.clear();
      _fetchTargetYearAdmissions();
    });

    ever(targetClassroom, (_) {
      individualTargets.clear();
      _cleanUpSelections();
      fetchTargetClassStudents(); // Panggil data siswa target untuk panel kanan
    });

    // Validasi ulang target siswa yang baru di-fetch
    ever(sourceStudents, (_) => _fetchTargetYearAdmissions());

    // Validasi ulang saat target individu berubah
    ever(individualTargets, (_) => _cleanUpSelections());
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    for (int i = -2; i <= 3; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  void _setDefaultYears() {
    final activeYear = setting.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    sourceRunningYear.value = activeYear;
    targetRunningYear.value = _getNextRunningYear(activeYear);
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  String _getNextRunningYear(String currentYearString) {
    try {
      final parts = currentYearString.split('-');
      final start = int.parse(parts[0]);
      final end = int.parse(parts[1]);
      return '${start + 1}-${end + 1}';
    } catch (e) {
      return currentYearString;
    }
  }

  // Getter untuk list siswa yang sudah di-filter via pencarian lokal
  List<StudentAdmissionModel> get filteredStudents {
    if (searchQuery.value.trim().isEmpty) return sourceStudents;
    return sourceStudents.where((s) => (s.name ?? '').toLowerCase().contains(searchQuery.value.trim().toLowerCase())).toList();
  }

  Future<void> fetchSourceStudents() async {
    // Kelas opsional, yang wajib hanya Tahun Ajaran
    if (sourceRunningYear.value == null) {
      sourceStudents.clear();
      selectedAdmissions.clear();
      individualTargets.clear();
      targetYearAdmissions.clear();
      return;
    }

    isLoading.value = true;
    try {
      Query query = dbRefs.studentAdmissionRef.where('running_year', isEqualTo: sourceRunningYear.value).where('admission_status', isEqualTo: 'active');

      // Jika kelas dipilih, tambahkan filter kelas
      if (sourceClassroom.value != null) {
        query = query.where('classroom_id', isEqualTo: sourceClassroom.value!.id);
      }

      final snap = await query.get();

      final students = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      // Sort client-side berdasarkan nama
      students.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));

      sourceStudents.value = students;
      selectedAdmissions.clear();
      individualTargets.clear();
    } catch (e) {
      debugPrint('Error fetching source students: $e');
      if (context.mounted) AppSnackbar.error(context, 'Gagal mengambil data siswa.');
    } finally {
      isLoading.value = false;
    }
  }

  // Mengambil daftar siswa yang sudah ada di dalam kelas target (panel kanan)
  Future<void> fetchTargetClassStudents() async {
    if (targetRunningYear.value == null || targetClassroom.value == null) {
      targetClassStudents.clear();
      return;
    }

    isLoadingTarget.value = true;
    try {
      final snap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: targetRunningYear.value).where('admission_status', isEqualTo: 'active').where('classroom_id', isEqualTo: targetClassroom.value!.id).get();

      final students = snap.docs.map((doc) => StudentAdmissionModel.fromFirestore(doc)).toList();

      // Sort client-side
      students.sort((a, b) => (a.name ?? '').toLowerCase().compareTo((b.name ?? '').toLowerCase()));
      targetClassStudents.value = students;
    } catch (e) {
      debugPrint('Error fetching target class students: $e');
    } finally {
      isLoadingTarget.value = false;
    }
  }

  // --- LOGIKA VALIDASI BACKGROUND ---
  Future<void> _fetchTargetYearAdmissions() async {
    if (sourceStudents.isEmpty || targetRunningYear.value == null) {
      targetYearAdmissions.clear();
      return;
    }

    isCheckingTarget.value = true;
    try {
      final map = <String, List<StudentAdmissionModel>>{};
      final userIds = sourceStudents.map((s) => s.userId).whereType<String>().toSet().toList();

      for (var i = 0; i < userIds.length; i += 30) {
        final end = (i + 30 < userIds.length) ? i + 30 : userIds.length;
        final chunk = userIds.sublist(i, end);

        final existingSnap = await dbRefs.studentAdmissionRef.where('running_year', isEqualTo: targetRunningYear.value).where('admission_status', isEqualTo: 'active').where('user_id', whereIn: chunk).get();

        for (var doc in existingSnap.docs) {
          final adm = StudentAdmissionModel.fromFirestore(doc);
          if (adm.userId != null) {
            map.putIfAbsent(adm.userId!, () => []).add(adm);
          }
        }
      }
      targetYearAdmissions.value = map;
      _cleanUpSelections();
    } catch (e) {
      debugPrint('Error fetching validation target admissions: $e');
    } finally {
      isCheckingTarget.value = false;
    }
  }

  // Cek duplikat atau kondisi tidak valid
  String? getDisableReason(StudentAdmissionModel student) {
    if (targetRunningYear.value == null || targetClassroom.value == null) return 'Pilih Target Kelas di atas';

    final specificTarget = individualTargets[student.id] ?? targetClassroom.value!;

    if (sourceRunningYear.value == targetRunningYear.value && sourceClassroom.value?.id == specificTarget.id) {
      return 'Tujuan & asal tidak boleh sama';
    }

    final existing = targetYearAdmissions[student.userId] ?? [];
    final bool supportsDualPaths = setting.schoolSetting.value?.supportsDualPaths ?? false;
    final int maxAllowedPaths = supportsDualPaths ? 2 : 1;

    // Jika sudah ada data di tahun target dan mencapai limit, tampilkan nama kelasnya
    if (existing.length >= maxAllowedPaths) {
      final classNames = existing.map((e) => e.className ?? 'Kelas Tidak Diketahui').join(' & ');
      return 'Sudah aktif di $classNames';
    }

    // Jika belum mencapai limit tapi sudah terdaftar di kelas target yang dipilih saat ini
    if (existing.any((e) => e.classroomId == specificTarget.id)) {
      return 'Sudah aktif di ${specificTarget.name}';
    }

    return null;
  }

  void _cleanUpSelections() {
    final invalidIds = selectedAdmissions.where((id) {
      final student = sourceStudents.firstWhereOrNull((s) => s.id == id);
      if (student == null) return true;
      return getDisableReason(student) != null;
    }).toList();

    for (var id in invalidIds) {
      selectedAdmissions.remove(id);
    }
  }

  void toggleSelectAll(bool selectAll) {
    if (targetClassroom.value == null) {
      AppSnackbar.warning(context, 'Pilih Target Classroom terlebih dahulu sebelum memilih siswa.');
      return;
    }

    if (selectAll) {
      // Pilih semua siswa valid berdasarkan hasil filter pencarian
      final validIds = filteredStudents.where((s) => getDisableReason(s) == null).map((e) => e.id!).toList();
      selectedAdmissions.assignAll(validIds);
    } else {
      selectedAdmissions.clear();
    }
  }

  void toggleSelection(String id) {
    if (targetClassroom.value == null) {
      AppSnackbar.warning(context, 'Pilih Target Classroom terlebih dahulu sebelum memilih siswa.');
      return;
    }

    if (selectedAdmissions.contains(id)) {
      selectedAdmissions.remove(id);
    } else {
      selectedAdmissions.add(id);
    }
  }

  void setIndividualTarget(String studentId, ClassroomModel classroom) {
    individualTargets[studentId] = classroom;
  }

  Future<Map<String, List<Map<String, dynamic>>>?> promoteStudents() async {
    if (selectedAdmissions.isEmpty) return null;
    if (targetRunningYear.value == null || targetClassroom.value == null) {
      AppSnackbar.warning(context, 'Tahun Ajaran dan Kelas Tujuan harus dipilih.');
      return null;
    }

    isPromoting.value = true;
    try {
      final bool supportsDualPaths = setting.schoolSetting.value?.supportsDualPaths ?? false;
      final int maxAllowedPaths = supportsDualPaths ? 2 : 1;

      final studentsToPromote = sourceStudents.where((s) => selectedAdmissions.contains(s.id)).toList();

      List<Map<String, dynamic>> successes = [];
      List<Map<String, dynamic>> skips = [];

      var batch = FirebaseFirestore.instance.batch();
      int batchCounter = 0;

      for (var student in studentsToPromote) {
        final specificTarget = individualTargets[student.id] ?? targetClassroom.value!;

        if (sourceRunningYear.value == targetRunningYear.value && sourceClassroom.value?.id == specificTarget.id) {
          skips.add({'name': student.name, 'reason': 'Tujuan & Asal Sama'});
          continue;
        }

        final existingAdmissions = targetYearAdmissions[student.userId] ?? [];
        if (existingAdmissions.length >= maxAllowedPaths) {
          skips.add({'name': student.name, 'reason': 'Limit Kelas Tercapai'});
          continue;
        }

        bool alreadyInTargetClass = existingAdmissions.any((e) => e.classroomId == specificTarget.id);
        if (alreadyInTargetClass) {
          skips.add({'name': student.name, 'reason': 'Telah Aktif di Target'});
          continue;
        }

        final newDocRef = dbRefs.studentAdmissionRef.doc();
        final String promotionNote = 'Dipromosikan dari ${student.className} (${student.runningYear}) ke ${specificTarget.name} (${targetRunningYear.value})';

        final newAdmission = student.copyWith(
          id: newDocRef.id,
          classroomId: specificTarget.id,
          className: specificTarget.name,
          runningYear: targetRunningYear.value,
          admissionStatus: 'active',
          note: student.note != null && student.note!.isNotEmpty ? '${student.note}\n$promotionNote' : promotionNote,
        );

        List<String> newIndex = _generateSearchIndex('${newAdmission.name} ${newAdmission.className} ${newAdmission.runningYear} active');
        batch.set(newDocRef, newAdmission.toFirestore()..addAll({'search_index': newIndex}));

        successes.add({'name': student.name, 'target': specificTarget.name});
        batchCounter++;

        if (batchCounter >= 400) {
          await batch.commit();
          batch = FirebaseFirestore.instance.batch();
          batchCounter = 0;
        }
      }

      if (batchCounter > 0) {
        await batch.commit();
      }

      selectedAdmissions.clear();
      individualTargets.clear();

      // Refresh state memori agar data validasi dan panel kanan terupdate otomatis
      _fetchTargetYearAdmissions();
      fetchTargetClassStudents();

      return {'successes': successes, 'skips': skips};
    } catch (e) {
      debugPrint('Error promoting students: $e');
      if (context.mounted) AppSnackbar.error(context, 'Terjadi kesalahan saat proses kenaikan kelas.');
      return null;
    } finally {
      isPromoting.value = false;
    }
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
}
