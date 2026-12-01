import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/online_exam/exam_event_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../../../../utils/services/academy_service.dart';

// TODO: Pastikan Anda menambahkan import AcademyService sesuai path di project Anda
// import 'package:skulhub/features/backend/.../academy_service.dart';

class OnlineExamEventFormController extends GetxController {
  final BuildContext context;
  final String? eventId;

  OnlineExamEventFormController({required this.context, this.eventId});

  final GlobalKey<FormBuilderState> formKey = GlobalKey<FormBuilderState>();
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();
  final InstitutionSettingController settingController = Get.find<InstitutionSettingController>();

  final isLoading = RxBool(false);
  final isSaving = RxBool(false);

  // Data Lists
  final availableClasses = RxList<Map<String, dynamic>>([]);
  final runningYears = RxList<String>([]);

  // Dropdown States
  final selectedYear = RxnString();
  final selectedSemester = RxnString();
  final selectedType = RxnString();
  final selectedStatus = RxnString();

  // Store initial form data here to pass to FormBuilder
  Map<String, dynamic> initialValues = {};

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  Future<void> _initializeData() async {
    print('event $eventId');

    isLoading.value = true;
    try {
      // 1. Generate Running Years (Sync)
      _generateRunningYears();

      // 2. Fetch Classes (Async) menggunakan AcademyService
      await _fetchClasses();

      if (eventId != null) {
        await _loadEventData();
      } else {
        // --- Defaults for New Event ---
        selectedYear.value = settingController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
        selectedStatus.value = 'DRAFT';
      }
    } catch (e) {
      debugPrint('Error initializing form: $e');
      AppSnackbar.error(context, AppHelper.translate("failed_load_data"));
    } finally {
      isLoading.value = false;
    }
  }

  void _generateRunningYears() {
    runningYears.clear();
    final currentYear = DateTime.now().year;
    for (int i = -4; i <= 4; i++) {
      final startYear = currentYear + i;
      final endYear = startYear + 1;
      runningYears.add('$startYear-$endYear');
    }
  }

  String _getDefaultRunningYear() {
    final currentYear = DateTime.now().year;
    return '$currentYear-${currentYear + 1}';
  }

  // --- LOGIKA FETCH CLASSES DIPERBARUI ---
  Future<void> _fetchClasses() async {
    try {
      // Menggunakan AcademyService agar hanya kelas dari tahun ajaran aktif yang terambil
      final classModels = await AcademyService.getClassroom();

      final classes = classModels.map((cls) {
        return {
          'id': cls.id,
          'name': cls.name ?? 'Unknown Class', // Sesuaikan properti name jika di ClassroomModel berbeda
        };
      }).toList();

      classes.sort((a, b) => (a['name'] as String).compareTo(b['name'] as String));
      availableClasses.assignAll(classes);
    } catch (e) {
      debugPrint('Error fetching classes: $e');
    }
  }

  Future<void> _loadEventData() async {
    final doc = await dbRefs.onlineExamEventRef.doc(eventId).get();
    if (doc.exists) {
      final event = ExamEventModel.fromSnapshot(doc);

      // Set Rx Variables for Custom Dropdowns
      selectedYear.value = event.academicYear;
      selectedSemester.value = event.semester;
      selectedType.value = event.type;
      selectedStatus.value = event.status;

      // Populate initialValues for FormBuilder fields
      initialValues = {
        'title': event.title,
        'description': event.description,
        'startDate': event.startDate,
        'endDate': event.endDate,
        'targetClassIds': event.targetClassIds,
        'running_year': event.academicYear,
      };
    }
  }

  bool _validateDropdowns() {
    if (selectedYear.value == null) {
      AppSnackbar.error(context, 'Please select Academic Year');
      return false;
    }
    if (selectedSemester.value == null) {
      AppSnackbar.error(context, 'Please select Semester');
      return false;
    }
    if (selectedType.value == null) {
      AppSnackbar.error(context, 'Please select Event Type');
      return false;
    }
    if (selectedStatus.value == null) {
      AppSnackbar.error(context, 'Please select Status');
      return false;
    }
    return true;
  }

  Future<void> saveData() async {
    // 1. Validate FormBuilder fields
    if (!(formKey.currentState?.saveAndValidate() ?? false)) {
      AppSnackbar.error(context, 'Please check the form for errors');
      return;
    }

    // 2. Validate Manual Dropdowns
    if (!_validateDropdowns()) return;

    isSaving.value = true;
    try {
      final formData = formKey.currentState!.value;

      // Date Validation
      final DateTime start = formData['startDate'];
      final DateTime end = formData['endDate'];
      if (end.isBefore(start)) {
        AppSnackbar.error(context, AppHelper.translate("end_date_cannot_be_before_start"));
        isSaving.value = false;
        return;
      }

      final model = ExamEventModel(
        id: eventId ?? '',
        title: formData['title'],
        description: formData['description'],
        academicYear: selectedYear.value!,
        semester: selectedSemester.value!,
        type: selectedType.value!,
        status: selectedStatus.value!,
        startDate: start,
        endDate: end,
        targetClassIds: List<String>.from(formData['targetClassIds'] ?? []),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      if (eventId == null) {
        final docRef = dbRefs.onlineExamEventRef.doc();
        final newModel = model.copyWith(id: docRef.id, createdAt: DateTime.now());
        await docRef.set(newModel.toMap());
        AppSnackbar.success(context, AppHelper.translate("exam_event_created_successfully"));
      } else {
        final updateData = model.toMap();
        updateData.remove('createdAt');
        updateData['updatedAt'] = Timestamp.now();
        await dbRefs.onlineExamEventRef.doc(eventId).update(updateData);
        AppSnackbar.success(context, AppHelper.translate("exam_event_updated_successfully"));
      }

      if (context.mounted) {
        context.pop(true);
      }
    } catch (e) {
      debugPrint('Error saving event: $e');
      AppSnackbar.error(context, 'Failed to save event: $e');
    } finally {
      isSaving.value = false;
    }
  }
}
