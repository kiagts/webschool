import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/subject/subject_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../../../../models/schedule/academic_schedule_model.dart';

class TeacherScheduleController extends GetxController {
  final firestoreRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController institutionSettingController = Get.find<InstitutionSettingController>();

  // Inject UserController
  final UserController _userController = Get.find<UserController>();

  final RxBool isLoading = true.obs;
  final RxList<DayConfig> dayConfigs = <DayConfig>[].obs;

  // Data Master
  final RxMap<String, ClassroomModel> classrooms = <String, ClassroomModel>{}.obs;
  final RxMap<String, SubjectModel> subjects = <String, SubjectModel>{}.obs;

  // Jadwal Guru: Map Key berupa "${day}_${slotNumber}" -> ScheduleSlot
  final RxMap<String, ScheduleSlot> mySlots = <String, ScheduleSlot>{}.obs;

  // Cache warna untuk mata pelajaran
  final RxMap<String, Color> subjectColors = <String, Color>{}.obs;

  String? runningYear;
  late String currentUserId;

  // --- Workers & Tracking ---
  Worker? _userWorker;
  String? _lastUserId;

  @override
  void onInit() {
    super.onInit();
    runningYear = institutionSettingController.schoolSetting.value?.runningYear ?? 'default';

    // Memantau perubahan userData dari UserController
    _userWorker = ever(_userController.userData, _handleUserChange);
  }

  @override
  void onReady() {
    super.onReady();
    // Panggil manual saat pertama kali controller siap
    _handleUserChange(_userController.userData.value);
  }

  @override
  void onClose() {
    _userWorker?.dispose();
    super.onClose();
  }

  void _handleUserChange(UserModel? user) {
    final newId = user?.id;

    // 1. Jika data user atau ID masih null (belum kelar init / logout)
    if (newId == null) {
      debugPrint("TeacherScheduleController: Menunggu userData siap...");
      isLoading.value = true;
      _lastUserId = null;
      return;
    }

    // 2. Filter: Jika ID baru sama dengan ID sebelumnya, skip proses fetch.
    if (newId == _lastUserId) {
      return;
    }

    // 3. Update track ID dan set currentUserId
    _lastUserId = newId;
    currentUserId = newId;

    debugPrint("TeacherScheduleController: Menjalankan fetch jadwal untuk user ID: $newId dengan role: ${user?.role}");

    // Memastikan kita hanya mengambil jadwal jika user benar-benar teacher
    if (user?.role == 'teacher') {
      fetchMySchedule();
    } else {
      debugPrint("TeacherScheduleController: Role bukan teacher. Skip fetch data.");
      isLoading.value = false;
    }
  }

  Future<void> fetchMySchedule() async {
    try {
      isLoading.value = true;
      if (!firestoreRefs.isAuthenticated) return;
      if (runningYear == null || runningYear!.isEmpty) runningYear = 'default';

      // 1. Fetch Day Configs (Pengaturan Hari dan Waktu)
      DocumentSnapshot settingsDoc = await firestoreRefs.scheduleRef.doc(runningYear).get();
      if (settingsDoc.exists) {
        final data = settingsDoc.data() as Map<String, dynamic>?;
        if (data != null && data.containsKey('dayConfigs')) {
          List<dynamic> configs = data['dayConfigs'];
          dayConfigs.value = configs.map((json) => DayConfig.fromJson(json)).toList();
        }
      }
      for (var config in dayConfigs) {
        config.ensureTimeRanges();
      }

      // 2. Fetch Data Paralel (Hanya mengambil slot milik guru ini)
      final results = await Future.wait([
        firestoreRefs.classroomRef.where('running_year', isEqualTo: runningYear).get(),
        firestoreRefs.subjectRef.where('running_year', isEqualTo: runningYear).get(),
        // Filter langsung dari Firestore berdasarkan currentUserId
        firestoreRefs.scheduleRef.doc(runningYear).collection('timeslot').where('teacherId', isEqualTo: currentUserId).get(),
      ]);

      QuerySnapshot classroomSnap = results[0];
      QuerySnapshot subjectSnap = results[1];
      QuerySnapshot slotSnap = results[2];

      classrooms.value = {for (var doc in classroomSnap.docs) doc.id: ClassroomModel.fromFirestore(doc)};
      subjects.value = {for (var doc in subjectSnap.docs) doc.id: SubjectModel.fromFirestore(doc)};

      // 3. Mapping Jadwal ke Format yang Mudah Dibaca UI
      mySlots.clear();
      for (var doc in slotSnap.docs) {
        final data = doc.data() as Map<String, dynamic>;
        ScheduleSlot slot = ScheduleSlot.fromJson(data);

        // Simpan dengan key unik per hari dan slot agar mudah diakses saat render List
        if (slot.day != null && slot.slotNumber != null) {
          mySlots['${slot.day}_${slot.slotNumber}'] = slot;
        }
      }
    } catch (e) {
      debugPrint('Error fetching teacher schedule: $e');
    } finally {
      isLoading.value = false;
    }
  }

  // Fungsi pembuat warna pastel berdasarkan ID Mapel
  Color getSubjectColor(String subjectId) {
    if (subjectColors.containsKey(subjectId)) return subjectColors[subjectId]!;

    final hash = subjectId.hashCode;
    int r = (hash & 0xFF0000) >> 16;
    int g = (hash & 0x00FF00) >> 8;
    int b = hash & 0x0000FF;

    // Pastel mixer
    r = (r + 255) ~/ 2;
    g = (g + 255) ~/ 2;
    b = (b + 255) ~/ 2;

    final color = Color.fromRGBO(r, g, b, 1.0);
    subjectColors[subjectId] = color;
    return color;
  }
}
