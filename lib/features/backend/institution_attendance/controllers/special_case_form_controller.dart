import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/institution_attendance/attendance_special_case_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/academy_service.dart';

class SpecialCaseFormController extends GetxController {
  final BuildContext context;
  final AttendanceSpecialCaseModel? existingCase;

  SpecialCaseFormController({required this.context, this.existingCase});

  final dbRefs = Get.find<FirestoreReferences>();
  final isSaving = false.obs;
  final isFetchingClasses = false.obs;

  // Form Controllers
  final titleController = TextEditingController();
  final descriptionController = TextEditingController();
  final noteController = TextEditingController();

  final checkInEarlyToleranceCtrl = TextEditingController();
  final checkInLateToleranceCtrl = TextEditingController();
  final checkOutEarlyToleranceCtrl = TextEditingController();
  final checkOutLateToleranceCtrl = TextEditingController();

  // State Variables
  final selectedType = 'holiday'.obs;
  final selectedParticipant = 'all'.obs;
  final selectedDate = Rxn<DateTime>();
  final startTime = Rxn<TimeOfDay>();
  final endTime = Rxn<TimeOfDay>();
  final allowDailyAttendance = false.obs;

  // Data Lists & Selections
  final availableClasses = RxList<Map<String, dynamic>>([]);
  final selectedClassIds = <String>[].obs;

  @override
  void onInit() {
    super.onInit();
    _fetchClasses();
    if (existingCase != null) {
      _populateForm();
    }
  }

  @override
  void onClose() {
    titleController.dispose();
    descriptionController.dispose();
    noteController.dispose();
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
          'name': cls.name ?? AppHelper.translate("unknown_class"),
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

  void _populateForm() {
    final data = existingCase!;
    titleController.text = data.title ?? '';
    descriptionController.text = data.description ?? '';
    noteController.text = data.note ?? '';
    selectedType.value = data.type;
    selectedParticipant.value = data.participantType;
    allowDailyAttendance.value = data.allowDailyAttendance;

    checkInEarlyToleranceCtrl.text = data.checkInEarlyTolerance?.toString() ?? '';
    checkInLateToleranceCtrl.text = data.checkInLateTolerance?.toString() ?? '';
    checkOutEarlyToleranceCtrl.text = data.checkOutEarlyTolerance?.toString() ?? '';
    checkOutLateToleranceCtrl.text = data.checkOutLateTolerance?.toString() ?? '';

    if (data.participantType == 'classroom' && data.participantIds != null) {
      selectedClassIds.assignAll(data.participantIds!);
    }

    if (data.date != null) {
      selectedDate.value = data.date!.toDate();
    }
    if (data.startAt != null) {
      startTime.value = TimeOfDay.fromDateTime(data.startAt!.toDate());
    }
    if (data.endAt != null) {
      endTime.value = TimeOfDay.fromDateTime(data.endAt!.toDate());
    }
  }

  Timestamp? _combineDateAndTime(DateTime? date, TimeOfDay? time) {
    if (date == null || time == null) return null;
    final combined = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    return Timestamp.fromDate(combined);
  }

  Future<void> saveCase() async {
    if (titleController.text.trim().isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("error_special_case_title_empty"));
      return;
    }
    if (selectedDate.value == null) {
      AppSnackbar.error(context, AppHelper.translate("error_event_date_empty"));
      return;
    }

    if (selectedParticipant.value == 'classroom' && selectedClassIds.isEmpty) {
      AppSnackbar.error(context, AppHelper.translate("error_target_class_empty"));
      return;
    }

    isSaving.value = true;
    try {
      final docRef = existingCase != null ? dbRefs.attendanceSpecialCasesRef.doc(existingCase!.id) : dbRefs.attendanceSpecialCasesRef.doc();

      final model = AttendanceSpecialCaseModel(
        id: docRef.id,
        title: titleController.text.trim(),
        description: descriptionController.text.trim(),
        note: noteController.text.trim(),
        type: selectedType.value,
        participantType: selectedParticipant.value,
        participantIds: selectedParticipant.value == 'classroom' ? selectedClassIds.toList() : [],
        date: Timestamp.fromDate(selectedDate.value!),
        startAt: _combineDateAndTime(selectedDate.value, startTime.value),
        endAt: _combineDateAndTime(selectedDate.value, endTime.value),
        allowDailyAttendance: allowDailyAttendance.value,

        checkInEarlyTolerance: int.tryParse(checkInEarlyToleranceCtrl.text.trim()),
        checkInLateTolerance: int.tryParse(checkInLateToleranceCtrl.text.trim()),
        checkOutEarlyTolerance: int.tryParse(checkOutEarlyToleranceCtrl.text.trim()),
        checkOutLateTolerance: int.tryParse(checkOutLateToleranceCtrl.text.trim()),

        createdAt: existingCase?.createdAt ?? Timestamp.now(),
        updatedAt: Timestamp.now(),
      );

      await docRef.set(model.toFirestore(exceptNull: true), SetOptions(merge: true));

      if (context.mounted) {
        AppSnackbar.success(context, AppHelper.translate("special_case_data_saved"));
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      debugPrint('Error saving special case: $e');
      if (context.mounted) AppSnackbar.error(context, AppHelper.translate("failed_to_save_data"));
    } finally {
      isSaving.value = false;
    }
  }
}
