import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

// TODO: Sesuaikan path import AcademyService ini dengan struktur folder Anda
// import 'package:skulhub/features/backend/.../academy_service.dart';

import '../../../../models/institution_attendance/attendance_special_case_model.dart';
import '../../../../utils/services/academy_service.dart';

class SpecialCaseListController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<AttendanceSpecialCaseModel>([]);
  final isLoading = false.obs;
  final BuildContext context;

  // Map untuk menyimpan ID Kelas -> Nama Kelas
  final classMap = <String, String>{}.obs;

  SpecialCaseListController({required this.context});

  @override
  void onInit() {
    super.onInit();
    fetchClasses();
    fetchData();
  }

  // --- MENGGUNAKAN ACADEMY SERVICE ---
  Future<void> fetchClasses() async {
    try {
      // Mengambil daftar kelas sesuai tahun ajaran aktif
      final classes = await AcademyService.getClassroom();

      for (var cls in classes) {
        classMap[cls.id ?? ''] = cls.name ?? '';
      }
    } catch (e) {
      debugPrint('Error fetching classes: $e');
    }
  }

  Future<void> fetchData() async {
    isLoading.value = true;
    try {
      final snapshot = await dbRefs.attendanceSpecialCasesRef.orderBy('date', descending: true).get();
      items.value = snapshot.docs.map((doc) => AttendanceSpecialCaseModel.fromFirestore(doc)).toList();
    } catch (e) {
      debugPrint('Error fetching special cases: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> deleteCase(String id) async {
    try {
      await dbRefs.attendanceSpecialCasesRef.doc(id).delete();
      items.removeWhere((item) => item.id == id);
      if (context.mounted) AppSnackbar.success(context, 'Special case deleted.');
    } catch (e) {
      if (context.mounted) AppSnackbar.error(context, 'Failed to delete.');
    }
  }
}
