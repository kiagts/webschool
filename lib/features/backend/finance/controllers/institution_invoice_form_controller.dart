// controllers/finance/institution_invoice_form_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/institution_setting_controller.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/classroom/classroom_model.dart';
import 'package:skulhub/models/student/student_admission_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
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
  CollectionReference get tuitionInvoicesRef {
    final schoolId = dbRefs.schoolId.value;
    if (schoolId == null) throw Exception("School ID is not set.");
    return dbRefs.tuitionInvoicesRef;
  }

  // State
  final isSaving = false.obs;
  final isLoading = true.obs;
  final formKey = GlobalKey<FormBuilderState>();
  final runningYears = RxList<String>([]);

  // Form Fields
  final title = RxString('');
  final description = RxString('');
  final amount = RxDouble(0.0); // Renamed from originalAmount
  final currency = RxString('IDR');
  final issuedAt = Rx<DateTime>(DateTime.now());
  final dueDate = Rxn<DateTime>();
  final selectedRunningYear = RxnString();
  final isPublished = false.obs; // Published / Unpublished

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

    if (invoiceData != null) {
      _loadData(invoiceData!);
    }

    fetchLookupData();
    selectedRunningYear.value ??= institutionController.schoolSetting.value?.runningYear ?? _getDefaultRunningYear();
  }

  void _generateRunningYears() {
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

  void _loadData(InstitutionInvoiceModel data) {
    title.value = data.title;
    description.value = data.description;
    amount.value = data.amount; // Renamed
    currency.value = data.currency;
    issuedAt.value = data.issuedAt.toDate();
    dueDate.value = data.dueDate?.toDate();
    selectedRunningYear.value = data.runningYear;
    isPublished.value = data.isPublished;
    targetType.value = data.targetType;
  }

  Future<void> fetchLookupData() async {
    isLoading.value = true;

    // --- MOCK DATA FETCH ---
    await Future.delayed(const Duration(milliseconds: 500));
    allStudents.value = await UserService.getStudentByClass('');
    allClassrooms.value = await AcademyService.getClassroom();

    if (invoiceData != null) {
      final data = invoiceData!;
      selectedStudents.assignAll(allStudents.where((s) => data.targetStudentIds.contains(s.id)));
      selectedClassrooms.assignAll(allClassrooms.where((c) => data.targetClassroomIds.contains(c.id)));
    }
    // --- END MOCK DATA FETCH ---
    isLoading.value = false;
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
    if (!formKey.currentState!.validate()) return;

    formKey.currentState!.save();
    isSaving.value = true;

    try {
      final targetStudentIds = selectedStudents.map((s) => s.id ?? 'xxx').toList();
      final targetClassroomIds = selectedClassrooms.map((c) => c.id ?? 'xxx').toList();

      final isNew = invoiceData == null;
      final docRef = isNew ? tuitionInvoicesRef.doc() : tuitionInvoicesRef.doc(invoiceData!.id);

      final dataInvoice = InstitutionInvoiceModel(
        id: docRef.id,
        schoolId: dbRefs.schoolId.value!,
        createdBy: dbRefs.auth.currentUser?.uid,
        title: title.value,
        description: description.value,
        amount: amount.value, // Renamed
        currency: currency.value,
        runningYear: selectedRunningYear.value!,

        targetStudentIds: targetType.value == InvoiceTargetType.byStudent ? targetStudentIds : [],
        targetClassroomIds: targetType.value == InvoiceTargetType.byClassroom ? targetClassroomIds : [],
        isGlobal: targetType.value == InvoiceTargetType.allStudents,
        targetType: targetType.value,

        issuedAt: Timestamp.fromDate(issuedAt.value),
        dueDate: dueDate.value != null ? Timestamp.fromDate(dueDate.value!) : null,

        isPublished: isPublished.value,

        updatedAt: Timestamp.now(),
      );

      if (isNew) {
        await docRef.set(dataInvoice.toFirestore());
        if (context.mounted) {
          AppSnackbar.success(context, 'Invoice created successfully.');
        }
        clearData();
      } else {
        await docRef.update(dataInvoice.toFirestore()..remove('id'));
        if (context.mounted) {
          AppSnackbar.success(context, 'Invoice updated successfully.');
          Navigator.pop(context);
        }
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
