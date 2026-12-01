import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/invoice_payment_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

// UI Status Enum (Distinct from the Model Status)
enum InvoiceStatus { paid, unpaid, partial }

class BillingPaymentController extends GetxController {
  // Dependencies
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // State
  final isLoading = true.obs;
  final isLoadingData = false.obs;

  // Filter State ('all', 'unpaid', 'paid')
  final filterStatus = 'all'.obs;

  // Parent/Child Data
  final myChildren = <UserModel>[].obs;
  final selectedChild = Rxn<UserModel>(); // Null means "All"

  // Financial Data
  final invoices = <InstitutionInvoiceModel>[].obs;
  final paymentsMap = <String, double>{}.obs;

  // --- ADMIN DATA ---
  final adminInvoicePercentages = <String, double>{}.obs;
  final adminInvoiceCounts = <String, String>{}.obs;

  @override
  void onInit() {
    super.onInit();
    _initialize();
  }

  Future<void> _initialize() async {
    isLoading.value = true;
    try {
      final role = userController.userData.value?.role;

      if (role == 'parent') {
        await fetchChildrenForParent();
      } else if (role == 'student') {
        final currentUser = userController.userData.value;
        if (currentUser != null) {
          await _fetchBillingData([currentUser.id!]);
        }
      } else if (role == 'admin') {
        await _fetchAdminData();
      }
    } catch (e) {
      debugPrint("Error initializing billing: $e");
    } finally {
      isLoading.value = false;
    }
  }

  void setFilter(String status) {
    filterStatus.value = status;
  }

  // --- 1. Parent Logic ---
  Future<void> fetchChildrenForParent() async {
    final parentId = userController.userData.value?.id;
    if (parentId == null) return;

    try {
      final relationSnapshot = await dbRefs.studentParentRef.where('parent_id', isEqualTo: parentId).get();
      final relations = relationSnapshot.docs.map((doc) => StudentParentModel.fromFirestore(doc)).toList();
      final studentIds = relations.map((r) => r.studentId).where((id) => id != null && id.isNotEmpty).toList();

      if (studentIds.isNotEmpty) {
        final students = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: dbRefs.userRef,
          listIds: studentIds,
          fromFirestore: UserModel.fromFirestore,
        );

        myChildren.value = students;
        selectChild(null); // Default to All Children
      }
    } catch (e) {
      debugPrint("Error fetching children for parent: $e");
    }
  }

  Future<void> selectChild(UserModel? child) async {
    selectedChild.value = child;

    List<String> targetIds = [];
    if (child != null) {
      targetIds.add(child.id!);
    } else {
      targetIds = myChildren.map((e) => e.id!).toList();
    }

    if (targetIds.isNotEmpty) {
      await _fetchBillingData(targetIds);
    } else {
      invoices.clear();
      paymentsMap.clear();
    }
  }

  // --- 2. Billing Data Fetching Logic (Student/Parent) ---
  Future<void> _fetchBillingData(List<String> targetStudentIds) async {
    isLoadingData.value = true;
    try {
      final safeIds = targetStudentIds.take(10).toList();

      if (safeIds.isEmpty) {
        invoices.clear();
        paymentsMap.clear();
        return;
      }

      // A. Fetch Invoices
      final invoiceSnap = await dbRefs.institutionInvoicesRef.where('target_student_ids', arrayContainsAny: safeIds).where('is_published', isEqualTo: true).get();

      final loadedInvoices = invoiceSnap.docs.map((doc) => InstitutionInvoiceModel.fromFirestore(doc)).toList();
      invoices.assignAll(loadedInvoices);

      // B. Fetch Payment Summaries (InvoicePaymentModel)
      // Note: We query the SUMMARY model, not the individual transactions
      final paymentSnap = await dbRefs.invoicePaymentsRef.where('student_id', whereIn: safeIds).get();

      // C. Map InvoiceId to Total Paid Amount
      final tempMap = <String, double>{};

      for (var doc in paymentSnap.docs) {
        try {
          final payment = InvoicePaymentModel.fromFirestore(doc);

          // FIX: Use 'amountCollected' instead of 'amountApplied'
          // We sum it up in case multiple children (in Parent View) share an Invoice ID logic
          // (Though usually Invoice IDs are unique per issuance, this handles grouping if needed)
          tempMap[payment.invoiceId] = (tempMap[payment.invoiceId] ?? 0) + payment.amountCollected;
        } catch (e) {
          debugPrint("Error parsing payment ${doc.id}: $e");
        }
      }

      paymentsMap.assignAll(tempMap);
    } catch (e) {
      debugPrint("Error fetching billing data: $e");
    } finally {
      isLoadingData.value = false;
    }
  }

  // --- 3. Admin Data Fetching Logic ---
  Future<void> _fetchAdminData() async {
    isLoadingData.value = true;
    try {
      // A. Fetch ALL published invoices
      final invoiceSnap = await dbRefs.institutionInvoicesRef.where('is_published', isEqualTo: true).get();
      final loadedInvoices = invoiceSnap.docs.map((doc) => InstitutionInvoiceModel.fromFirestore(doc)).toList();
      invoices.assignAll(loadedInvoices);

      if (loadedInvoices.isEmpty) return;

      // B. Fetch All Payment Summaries
      final paymentSnap = await dbRefs.invoicePaymentsRef.get();

      // C. Aggregation: Map<InvoiceID, Map<StudentID, TotalPaid>>
      final aggregation = <String, Map<String, double>>{};

      for (var doc in paymentSnap.docs) {
        final p = InvoicePaymentModel.fromFirestore(doc);

        // FIX: Check if amountCollected > 0 instead of checking 'applied' status
        if (p.amountCollected > 0) {
          if (!aggregation.containsKey(p.invoiceId)) {
            aggregation[p.invoiceId] = {};
          }
          // FIX: Use 'studentId' instead of 'userId'
          // FIX: Use 'amountCollected' instead of 'amountApplied'
          aggregation[p.invoiceId]![p.studentId] = p.amountCollected;
        }
      }

      // D. Calculate Percentages
      final tempPercents = <String, double>{};
      final tempCounts = <String, String>{};

      for (var inv in loadedInvoices) {
        final totalStudents = inv.targetStudentIds.length;
        if (totalStudents == 0) {
          tempPercents[inv.id] = 0.0;
          tempCounts[inv.id] = "0/0";
          continue;
        }

        int fullyPaidCount = 0;
        final paymentsForInvoice = aggregation[inv.id] ?? {};

        for (var studentId in inv.targetStudentIds) {
          final paidAmount = paymentsForInvoice[studentId] ?? 0.0;
          // Check if paid amount covers the invoice amount (allowing small margin for float errors)
          if (paidAmount >= (inv.amount - 1)) {
            fullyPaidCount++;
          }
        }

        tempPercents[inv.id] = fullyPaidCount / totalStudents;
        tempCounts[inv.id] = "$fullyPaidCount/$totalStudents";
      }

      adminInvoicePercentages.assignAll(tempPercents);
      adminInvoiceCounts.assignAll(tempCounts);
    } catch (e) {
      debugPrint("Error fetching admin data: $e");
    } finally {
      isLoadingData.value = false;
    }
  }

  // --- 4. Helper Getters for UI ---

  InvoiceStatus getStatus(InstitutionInvoiceModel invoice) {
    if (userController.userData.value?.role == 'admin') return InvoiceStatus.partial;

    final paid = paymentsMap[invoice.id] ?? 0.0;

    // CALCULATE MULTIPLIER:
    // How many of the currently viewed children are assigned to this invoice?
    int multiplier = 0;

    if (selectedChild.value != null) {
      // Viewing Single Child: Multiplier is 1 if they are in the target list
      if (invoice.targetStudentIds.contains(selectedChild.value!.id)) {
        multiplier = 1;
      }
    } else {
      // Viewing All Children: Count how many of my children are in the target list
      for (var child in myChildren) {
        if (invoice.targetStudentIds.contains(child.id)) {
          multiplier++;
        }
      }
    }

    // If no children are assigned (shouldn't happen in view), treat as 1 to avoid div/0 or 0 logic
    if (multiplier == 0) multiplier = 1;

    final totalDue = invoice.amount * multiplier;

    // Use a small buffer (amount - 1) to handle potential floating point issues
    if (paid >= totalDue - 1) return InvoiceStatus.paid;
    if (paid > 0) return InvoiceStatus.partial;
    return InvoiceStatus.unpaid;
  }

  List<InstitutionInvoiceModel> get filteredInvoices {
    if (userController.userData.value?.role == 'admin') return invoices;

    if (filterStatus.value == 'all') return invoices;

    return invoices.where((i) {
      final status = getStatus(i);
      if (filterStatus.value == 'paid') {
        return status == InvoiceStatus.paid;
      } else {
        return status != InvoiceStatus.paid;
      }
    }).toList();
  }
}
