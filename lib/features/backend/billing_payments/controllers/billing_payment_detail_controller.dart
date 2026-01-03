import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:go_router/go_router.dart'; // Add go_router import
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/invoice_payment_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/student/student_parent_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

import '../views/billing_payment_checkout_screen.dart';

class BillingPaymentDetailController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  final String invoiceId;

  BillingPaymentDetailController({
    required this.invoiceId,
  });

  // --- State ---
  final isLoading = true.obs;
  final invoice = Rxn<InstitutionInvoiceModel>();
  final studentPaymentDetails = <StudentPaymentDetail>[].obs;
  final adminStudentStatuses = <AdminStudentPaymentStatus>[].obs;
  final totalCollected = 0.0.obs;
  final paidStudentCount = 0.obs;

  @override
  void onInit() {
    super.onInit();
    _fetchInvoiceAndDetails();
  }

  // ---------------- NEW PAYMENT LOGIC ----------------

  void handlePaymentAction(BuildContext context, StudentPaymentDetail detail) {
    // 1. Check if there is any transaction with status 'pending'
    final pendingTransaction = detail.transactions.firstWhereOrNull(
      (t) => t.status == TransactionStatus.pending,
    );

    if (pendingTransaction != null) {
      // 2. Found pending -> Show Informational Dialog
      _showPendingTransactionDialog(context, pendingTransaction);
    } else {
      // 3. No pending -> Proceed to Create New
      initiatePayment(context, detail);
    }
  }

  /// UPDATED: Dialog strictly informs user to finish/cancel via status page
  void _showPendingTransactionDialog(BuildContext context, TransactionModel pendingTrans) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("Pending Transaction Exists"),
        content: const Text(
          "You already have a pending transaction.\n\n"
          "Please finish or cancel the previous transaction before initiating a new one.",
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Close"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(ctx);
              // Navigate to payment status page
              context.push('/payment-status/${pendingTrans.gateway}?order_id=${pendingTrans.id}');
            },
            child: const Text("Check Status"),
          ),
        ],
      ),
    );
  }

  void initiatePayment(BuildContext context, StudentPaymentDetail detail) {
    if (invoice.value == null) return;

    final total = invoice.value!.amount;
    final paid = detail.payment?.amountCollected ?? 0.0;
    final remaining = total - paid;

    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("This bill is already fully paid.")),
      );
      return;
    }

    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (context) => BillingPaymentCheckoutScreen(
              invoice: invoice.value!,
              student: detail.student,
              amountToPay: remaining,
            ),
          ),
        )
        .then((_) {
          _fetchInvoiceAndDetails();
        });
  }

  // Re-include the fetch logic and helpers to ensure the class is complete
  Future<void> _fetchInvoiceAndDetails() async {
    isLoading.value = true;
    try {
      final docSnapshot = await dbRefs.institutionInvoicesRef.doc(invoiceId).get();
      if (!docSnapshot.exists) {
        isLoading.value = false;
        return;
      }
      invoice.value = InstitutionInvoiceModel.fromFirestore(docSnapshot);
      final role = userController.userData.value?.role;
      if (role == 'admin') {
        await _fetchAdminData();
      } else {
        await _fetchUserFamilyData(role);
      }
    } catch (e) {
      debugPrint("Error fetching billing details: $e");
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchUserFamilyData(String? role) async {
    final currentUser = userController.userData.value;
    if (currentUser == null || invoice.value == null) return;

    List<String> targetIdsToFetch = [];
    if (role == 'student') {
      if (invoice.value!.targetStudentIds.contains(currentUser.id)) {
        targetIdsToFetch.add(currentUser.id!);
      }
    } else if (role == 'parent') {
      final relationSnap = await dbRefs.studentParentRef.where('parent_id', isEqualTo: currentUser.id).get();
      final myChildIds = relationSnap.docs.map((d) => StudentParentModel.fromFirestore(d).studentId).whereType<String>().toList();
      targetIdsToFetch = myChildIds.where((id) => invoice.value!.targetStudentIds.contains(id)).toList();
    }

    if (targetIdsToFetch.isEmpty) return;

    final userSnap = await dbRefs.userRef.where(FieldPath.documentId, whereIn: targetIdsToFetch.take(10).toList()).get();
    final students = userSnap.docs.map((d) => UserModel.fromFirestore(d)).toList();
    final tempDetails = <StudentPaymentDetail>[];

    for (var student in students) {
      final paymentSnap = await dbRefs.invoicePaymentsRef.where('invoice_id', isEqualTo: invoice.value!.id).where('student_id', isEqualTo: student.id).limit(1).get();
      InvoicePaymentModel? paymentModel;
      List<TransactionModel> transactions = [];
      if (paymentSnap.docs.isNotEmpty) {
        paymentModel = InvoicePaymentModel.fromFirestore(paymentSnap.docs.first);
        final transSnap = await dbRefs.transactionsRef.where('invoice_payment_id', isEqualTo: paymentModel.id).orderBy('created_at', descending: true).get();
        transactions = transSnap.docs.map((d) => TransactionModel.fromFirestore(d)).toList();
      }
      tempDetails.add(StudentPaymentDetail(student: student, payment: paymentModel, transactions: transactions));
    }
    studentPaymentDetails.assignAll(tempDetails);
  }

  Future<void> _fetchAdminData() async {
    // ... [Admin logic from previous file]
    final inv = invoice.value!;
    if (inv.targetStudentIds.isEmpty) return;
    final paymentsSnap = await dbRefs.invoicePaymentsRef.where('invoice_id', isEqualTo: inv.id).get();
    final payments = paymentsSnap.docs.map((d) => InvoicePaymentModel.fromFirestore(d)).toList();
    final paymentMap = {for (var p in payments) p.studentId: p};

    List<UserModel> allStudents = [];
    final chunks = _chunkList(inv.targetStudentIds, 10);
    for (var chunk in chunks) {
      if (chunk.isEmpty) continue;
      final userSnap = await dbRefs.userRef.where(FieldPath.documentId, whereIn: chunk).get();
      allStudents.addAll(userSnap.docs.map((d) => UserModel.fromFirestore(d)));
    }

    double tempCollected = 0.0;
    int tempPaidCount = 0;
    List<AdminStudentPaymentStatus> statusList = [];
    for (var student in allStudents) {
      final payment = paymentMap[student.id];
      final collected = payment?.amountCollected ?? 0.0;
      final isPaid = collected >= (inv.amount - 1);
      tempCollected += collected;
      if (isPaid) tempPaidCount++;
      statusList.add(AdminStudentPaymentStatus(student: student, payment: payment, amountPaid: collected, isFullyPaid: isPaid));
    }
    totalCollected.value = tempCollected;
    paidStudentCount.value = tempPaidCount;
    adminStudentStatuses.assignAll(statusList);
  }

  // Alert Helpers
  int get unpaidChildCount {
    if (invoice.value == null) return 0;
    final totalAmount = invoice.value!.amount;
    return studentPaymentDetails.where((detail) {
      final paid = detail.payment?.amountCollected ?? 0.0;
      return paid < (totalAmount - 1);
    }).length;
  }

  bool get isAllChildrenPaid => studentPaymentDetails.isNotEmpty && unpaidChildCount == 0;
  double get totalFamilyRemaining {
    if (invoice.value == null) return 0.0;
    double sum = 0.0;
    for (var detail in studentPaymentDetails) {
      final paid = detail.payment?.amountCollected ?? 0.0;
      final remaining = invoice.value!.amount - paid;
      if (remaining > 0) sum += remaining;
    }
    return sum;
  }

  List<List<T>> _chunkList<T>(List<T> list, int chunkSize) {
    List<List<T>> chunks = [];
    for (var i = 0; i < list.length; i += chunkSize) {
      chunks.add(list.sublist(i, i + chunkSize > list.length ? list.length : i + chunkSize));
    }
    return chunks;
  }
}

class StudentPaymentDetail {
  final UserModel student;
  final InvoicePaymentModel? payment;
  final List<TransactionModel> transactions;
  StudentPaymentDetail({required this.student, this.payment, this.transactions = const []});
}

class AdminStudentPaymentStatus {
  final UserModel student;
  final InvoicePaymentModel? payment;
  final double amountPaid;
  final bool isFullyPaid;
  AdminStudentPaymentStatus({required this.student, this.payment, required this.amountPaid, required this.isFullyPaid});
}
