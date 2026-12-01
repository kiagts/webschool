import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
// 1. Import Cloud Function References
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/utils/services/academy_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class InstitutionInvoiceFormController extends GetxController {
  final InstitutionInvoiceModel? invoiceData;
  InstitutionInvoiceFormController({this.invoiceData});

  // Dependencies
  final dbRefs = Get.find<FirestoreReferences>();
  final institutionController = Get.find<InstitutionSettingController>();

  // Collections Reference
  CollectionReference get institutionInvoicesRef {
    final schoolId = dbRefs.schoolId.value;
    if (schoolId == null) throw Exception("School ID is not set.");
    return dbRefs.institutionInvoicesRef;
  }

  // State
  final isSaving = false.obs;
  final isLoading = true.obs;
  final formKey = GlobalKey<FormBuilderState>();
  final runningYears = RxList<String>([]);

  // Form Fields
  final title = RxString('');
  final description = RxString('');
  final amount = RxDouble(0.0);
  final currency = RxString('IDR');
  final issuedAt = Rx<DateTime>(DateTime.now());
  final dueDate = Rxn<DateTime>();
  final selectedRunningYear = RxnString();
  final isPublished = false.obs;

  // Targeting Fields
  final targetType = InvoiceTargetType.byStudent.obs;
  final selectedStudents = RxList<UserModel>();
  final selectedClassrooms = RxList<ClassroomModel>();

  // Lookup Data
  final allStudents = RxList<UserModel>();
  final allClassrooms = RxList<ClassroomModel>();

  @override
  void onInit() {
    super.onInit();
    _generateRunningYears();

    // Set default running year if not editing
    if (invoiceData == null) {
      selectedRunningYear.value = institutionController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
    } else {
      _loadData(invoiceData!);
    }

    fetchLookupData();
  }

  void _generateRunningYears() {
    final currentYear = DateTime.now().year;
    // Generate a range of years, e.g., 4 years back and 4 years forward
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

  void _loadData(InstitutionInvoiceModel data) {
    title.value = data.title;
    description.value = data.description;
    amount.value = data.amount;
    currency.value = data.currency;
    issuedAt.value = data.issuedAt.toDate();
    dueDate.value = data.dueDate?.toDate();
    selectedRunningYear.value = data.runningYear;
    isPublished.value = data.isPublished;
    targetType.value = data.targetType;

    // Note: selectedStudents/Classrooms will be populated in fetchLookupData
    // after we have the full list of options.
  }

  Future<void> fetchLookupData() async {
    isLoading.value = true;
    try {
      // Fetch fresh lists
      allStudents.value = await UserService.getStudentByClass(''); // Empty string usually fetches all
      allClassrooms.value = await AcademyService.getClassroom();

      // If editing, map the stored IDs back to the actual objects
      if (invoiceData != null) {
        final data = invoiceData!;

        if (data.targetType == InvoiceTargetType.byStudent) {
          selectedStudents.assignAll(allStudents.where((s) => data.targetStudentIds.contains(s.id)));
        } else if (data.targetType == InvoiceTargetType.byClassroom) {
          selectedClassrooms.assignAll(allClassrooms.where((c) => data.targetClassroomIds.contains(c.id)));
        }
      }
    } catch (e) {
      debugPrint("Error fetching lookup data: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void clearData() {
    title.value = '';
    description.value = '';
    amount.value = 0.0;
    issuedAt.value = DateTime.now();
    dueDate.value = null;
    isPublished.value = false;
    targetType.value = InvoiceTargetType.byStudent;
    selectedStudents.clear();
    selectedClassrooms.clear();
    formKey.currentState?.reset();
  }

  Future<void> submit(BuildContext context) async {
    // 1. Validation
    if (formKey.currentState?.saveAndValidate() != true) return;

    // Additional validation for targets
    if (targetType.value == InvoiceTargetType.byStudent && selectedStudents.isEmpty) {
      AppSnackbar.error(context, 'Please select at least one student.');
      return;
    }
    if (targetType.value == InvoiceTargetType.byClassroom && selectedClassrooms.isEmpty) {
      AppSnackbar.error(context, 'Please select at least one classroom.');
      return;
    }

    isSaving.value = true;

    try {
      final isNew = invoiceData == null;
      // If new, generate ID. If editing, use existing ID.
      final docRef = isNew ? institutionInvoicesRef.doc() : institutionInvoicesRef.doc(invoiceData!.id);

      // 2. Prepare Metadata (The "Header" of the invoice)
      // We explicitly DO NOT set the target lists here. The Cloud Function handles that.
      final dataInvoice = InstitutionInvoiceModel(
        id: docRef.id,
        schoolId: dbRefs.schoolId.value!,
        createdBy: dbRefs.auth.currentUser?.uid,
        title: title.value,
        description: description.value,
        amount: amount.value,
        currency: currency.value,
        runningYear: selectedRunningYear.value!,

        // Pass empty lists/defaults. We strip these before saving to avoid overwriting CF work.
        targetStudentIds: [],
        targetClassroomIds: [],
        isGlobal: false,
        targetType: targetType.value, // Used for UI display, but CF is source of truth

        issuedAt: Timestamp.fromDate(issuedAt.value),
        dueDate: dueDate.value != null ? Timestamp.fromDate(dueDate.value!) : null,
        isPublished: isPublished.value,
        updatedAt: Timestamp.now(),
      );

      // Convert to Map
      final firestoreData = dataInvoice.toFirestore();

      // Remove target fields so we don't accidentally clear the list while the CF is running
      firestoreData.remove('target_student_ids');
      firestoreData.remove('target_classroom_ids');
      // We can update target_type, but let's consistency let the CF handle the "State"
      firestoreData.remove('target_type');
      firestoreData.remove('is_global');

      if (!isNew) firestoreData.remove('id');

      // 3. Save Invoice Header to Firestore
      if (isNew) {
        await docRef.set(firestoreData);
      } else {
        await docRef.set(firestoreData, SetOptions(merge: true));
      }

      // 4. Prepare Target Payload for Cloud Function
      List<String> targetIds = [];
      if (targetType.value == InvoiceTargetType.byStudent) {
        targetIds = selectedStudents.map((s) => s.id!).toList();
      } else if (targetType.value == InvoiceTargetType.byClassroom) {
        targetIds = selectedClassrooms.map((c) => c.id!).toList();
      }
      // If Global, we send empty list; CF knows to fetch all.

      // 5. Call Cloud Function
      // This function resolves the IDs and performs the "Safety Check" (blocking removal of paid students)
      final result = await setInstitutionInvoiceTargets.call({
        'schoolId': dbRefs.schoolId.value,
        'invoiceId': docRef.id,
        'targetType': targetType.value.name, // "byStudent", "byClassroom", "allStudents"
        'targetIds': targetIds,
      });

      // 6. Handle Response
      final response = result.data as Map<dynamic, dynamic>;

      if (context.mounted) {
        if (response['warning'] != null) {
          // Show specific warning if paid students were kept
          AppSnackbar.success(context, 'Saved with note: ${response['warning']}');
        } else {
          AppSnackbar.success(context, isNew ? 'Invoice created successfully.' : 'Invoice updated successfully.');
        }

        Navigator.pop(context);
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, 'Error saving invoice: $e');
      }
    } finally {
      isSaving.value = false;
    }
  }
}
