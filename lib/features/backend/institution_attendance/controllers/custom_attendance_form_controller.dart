import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/institution_attendance/custom_attendance_session_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/academy_service.dart';

// TODO: Sesuaikan path import AcademyService ini
// import 'package:skulhub/features/backend/.../academy_service.dart';

class CustomAttendanceFormController extends GetxController {
  final BuildContext context;
  final CustomAttendanceSessionModel? existingSession;

  CustomAttendanceFormController({required this.context, this.existingSession});

  final dbRefs = Get.find<FirestoreReferences>();
  final isSaving = false.obs;
  final isFetchingClasses = false.obs;

  // Form
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();

  // --- 4 FORM CONTROLLERS BARU UNTUK TOLERANSI ---
  final checkInEarlyToleranceCtrl = TextEditingController();
  final checkInLateToleranceCtrl = TextEditingController();
  final checkOutEarlyToleranceCtrl = TextEditingController();
  final checkOutLateToleranceCtrl = TextEditingController();

  // State
  final selectedDate = Rxn<DateTime>();
  final startTime = Rxn<TimeOfDay>();
  final endTime = Rxn<TimeOfDay>();
  final selectedParticipant = 'all'.obs;
  final isClose = RxBool(false);

  // Classes
  final availableClasses = RxList<Map<String, dynamic>>([]);
  final selectedClassIds = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _fetchClasses();
    if (existingSession != null) {
      _populateForm();
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    descriptionController.dispose();
    checkInEarlyToleranceCtrl.dispose();
    checkInLateToleranceCtrl.dispose();
    checkOutEarlyToleranceCtrl.dispose();
    checkOutLateToleranceCtrl.dispose();
    super.onClose();
  }

  Future<void> _fetchClasses() async {
    isFetchingClasses.value = true;
    try {
      final classModels = await AcademyService.getClassroom();
      final classes = classModels.map((cls) {
        return {
          'id': cls.id,
          'name': cls.name ?? 'Unknown Class',
        };
      }).toList();

      classes.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      availableClasses.assignAll(classes);
    } catch (e) {
      debugPrint('Error fetching classes: $e');
    } finally {
      isFetchingClasses.value = false;
    }
  }

  TimeOfDay? _parseTime(String timeStr) {
    if (timeStr.isEmpty) return null;
    final parts = timeStr.split(':');
    if (parts.length == 2) {
      return TimeOfDay(hour: int.tryParse(parts[0]) ?? 0, minute: int.tryParse(parts[1]) ?? 0);
    }
    return null;
  }

  String _formatTime(TimeOfDay? time) {
    if (time == null) return "00:00";
    return '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
  }

  void _populateForm() {
    final data = existingSession!;
    titleController.text = data.title;
    descriptionController.text = data.description;
    selectedDate.value = data.date.toDate();
    startTime.value = _parseTime(data.startTime);
    endTime.value = _parseTime(data.endTime);
    selectedParticipant.value = data.targetParticipants;
    isClose.value = data.isClosed;

    // Populasikan 4 Toleransi (Biarkan kosong jika null)
    checkInEarlyToleranceCtrl.text = data.checkInEarlyTolerance?.toString() ?? '';
    checkInLateToleranceCtrl.text = data.checkInLateTolerance?.toString() ?? '';
    checkOutEarlyToleranceCtrl.text = data.checkOutEarlyTolerance?.toString() ?? '';
    checkOutLateToleranceCtrl.text = data.checkOutLateTolerance?.toString() ?? '';

    if (data.targetParticipants == 'selected_groups' && data.targetGroupIds != null) {
      selectedClassIds.assignAll(data.targetGroupIds!);
    }
  }

  Future<void> saveSession() async {
    if (titleController.text.trim().isEmpty) {
      AppSnackbar.error(context, 'Judul acara tidak boleh kosong.');
      return;
    }
    if (selectedDate.value == null) {
      AppSnackbar.error(context, 'Silakan pilih tanggal acara.');
      return;
    }
    if (startTime.value == null || endTime.value == null) {
      AppSnackbar.error(context, 'Silakan tentukan jam mulai dan selesai.');
      return;
    }
    if (selectedParticipant.value == 'selected_groups' && selectedClassIds.isEmpty) {
      AppSnackbar.error(context, 'Silakan pilih minimal satu kelas target.');
      return;
    }

    isSaving.value = true;
    try {
      final docRef = existingSession != null ? dbRefs.customAttendancesRef.doc(existingSession!.id) : dbRefs.customAttendancesRef.doc();

      final model = CustomAttendanceSessionModel(
        id: docRef.id,
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        date: Timestamp.fromDate(selectedDate.value!),
        startTime: _formatTime(startTime.value),
        endTime: _formatTime(endTime.value),
        targetParticipants: selectedParticipant.value,
        targetGroupIds: selectedParticipant.value == 'selected_groups' ? selectedClassIds.toList() : [],
        isClosed: isClose.value,
        createdAt: existingSession?.createdAt ?? Timestamp.now(),
        updatedAt: Timestamp.now(),
        totalExpected: existingSession?.totalExpected ?? 0,
        presentCount: existingSession?.presentCount ?? 0,

        // --- 4 PARAMETER TOLERANSI (Optional Override) ---
        checkInEarlyTolerance: int.tryParse(checkInEarlyToleranceCtrl.text.trim()),
        checkInLateTolerance: int.tryParse(checkInLateToleranceCtrl.text.trim()),
        checkOutEarlyTolerance: int.tryParse(checkOutEarlyToleranceCtrl.text.trim()),
        checkOutLateTolerance: int.tryParse(checkOutLateToleranceCtrl.text.trim()),
      );

      await docRef.set(model.toFirestore(exceptNull: true), SetOptions(merge: true));

      if (context.mounted) {
        AppSnackbar.success(context, 'Sesi absensi acara berhasil disimpan.');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      debugPrint('Error saving custom attendance: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_save_data"));
    } finally {
      isSaving.value = false;
    }
  }
}