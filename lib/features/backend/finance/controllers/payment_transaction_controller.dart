import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class PaymentTransactionController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  // --- State ---
  var transactions = <TransactionModel>[].obs;
  var userMap = <String, UserModel>{}.obs;
  var invoiceMap = <String, InstitutionInvoiceModel>{}.obs;

  var isLoading = true.obs;
  var isFetchingMore = false.obs;
  var hasMore = true.obs;

  // --- Pagination ---
  final int _limit = 15;
  DocumentSnapshot? _lastDocument;

  // --- Filters ---
  var selectedStatus = 'All'.obs;
  TextEditingController searchController = TextEditingController();
  Timer? _debounce;

  @override
  void onInit() {
    super.onInit();
    initialLoad();
  }

  @override
  void onClose() {
    searchController.dispose();
    _debounce?.cancel();
    super.onClose();
  }

  // --- Actions ---

  void onSearchChanged(String val) {
    if (_debounce?.isActive ?? false) _debounce!.cancel();
    _debounce = Timer(const Duration(milliseconds: 600), () {
      initialLoad();
    });
  }

  void onFilterChanged(String val) {
    selectedStatus.value = val;
    initialLoad();
  }

  Future<void> initialLoad() async {
    isLoading.value = true;
    transactions.clear();
    userMap.clear();
    invoiceMap.clear();
    _lastDocument = null;
    hasMore.value = true;

    await _fetchData();
    isLoading.value = false;
  }

  Future<void> loadMore() async {
    if (isFetchingMore.value || !hasMore.value) return;
    isFetchingMore.value = true;
    await _fetchData();
    isFetchingMore.value = false;
  }

  Future<void> _fetchData() async {
    try {
      Query query = dbRefs.transactionsRef;

      // Filter Logic
      if (searchController.text.isNotEmpty) {
        // Direct Search (Bypassing pagination for specific ID)
        query = query.where('reference_id', isEqualTo: searchController.text.trim());
      } else {
        if (selectedStatus.value != 'All') {
          query = query.where('status', isEqualTo: selectedStatus.value);
        }
        query = query.orderBy('created_at', descending: true);
        query = query.limit(_limit);

        if (_lastDocument != null) {
          query = query.startAfterDocument(_lastDocument!);
        }
      }

      QuerySnapshot snapshot = await query.get();

      if (snapshot.docs.length < _limit) {
        hasMore.value = false;
      }
      if (snapshot.docs.isNotEmpty) {
        _lastDocument = snapshot.docs.last;
      }

      List<TransactionModel> newTx = snapshot.docs.map((doc) => TransactionModel.fromFirestore(doc)).toList();

      if (newTx.isNotEmpty) {
        // Batch fetch related data to avoid N+1 queries
        await _fetchRelatedData(newTx);
        transactions.addAll(newTx);
      }
    } catch (e) {
      debugPrint("Error fetching transactions: $e");
      // Since this might run in onInit without context, we avoid showing a Snackbar here.
      // You could set an error state variable if you want to show a UI error message.
    }
  }

  /// Efficiently fetches Users and Invoices for the current batch of transactions
  Future<void> _fetchRelatedData(List<TransactionModel> txs) async {
    final userIds = <String>{};
    final invoiceIds = <String>{};

    for (var tx in txs) {
      if (tx.userId.isNotEmpty && !userMap.containsKey(tx.userId)) {
        userIds.add(tx.userId);
      }
      if (tx.invoiceId != null && tx.invoiceId!.isNotEmpty && !invoiceMap.containsKey(tx.invoiceId)) {
        invoiceIds.add(tx.invoiceId!);
      }
    }

    // 1. Fetch Users
    if (userIds.isNotEmpty) {
      final users = await FirebaseService.getItemsByListId<UserModel>(
        collectionRef: dbRefs.userRef,
        listIds: userIds.toList(),
        fromFirestore: UserModel.fromFirestore,
      );
      for (var u in users) {
        if (u.id != null) userMap[u.id!] = u;
      }
    }

    // 2. Fetch Invoices
    if (invoiceIds.isNotEmpty) {
      final invoiceRef = dbRefs.institutionInvoicesRef;
      final invoices = await FirebaseService.getItemsByListId<InstitutionInvoiceModel>(
        collectionRef: invoiceRef,
        listIds: invoiceIds.toList(),
        fromFirestore: InstitutionInvoiceModel.fromFirestore,
      );
      for (var inv in invoices) {
        invoiceMap[inv.id] = inv;
      }
    }
  }

  // --- Approval / Rejection Logic ---

  Future<void> processTransaction(BuildContext context, String txId, String schoolId, bool approve) async {
    try {
      // Show standard loading dialog
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      final functionName = approve ? approveBankTransfer : rejectBankTransfer;
      final payload = {
        'schoolId': schoolId,
        'transactionId': txId,
        if (!approve) 'reason': 'Admin rejected manually',
      };

      final result = await functionName.call(payload);

      // Close Dialog using Navigator
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        if (context.mounted) {
          if (approve) {
            AppSnackbar.success(context, "Transaction approved successfully");
          } else {
            AppSnackbar.info(context, "Transaction rejected");
          }
        }
        // Refresh List
        initialLoad();
      } else {
        throw data['message'] ?? "Unknown error";
      }
    } catch (e) {
      // Close Dialog if still open
      if (context.mounted && Navigator.canPop(context)) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    }
  }
}
