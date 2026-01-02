import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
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

  // Replaced TextEditingController with a reactive string for the query logic
  var searchQuery = ''.obs;

  @override
  void onInit() {
    super.onInit();
    initialLoad();
  }

  // --- Data Fetching ---

  Future<void> initialLoad() async {
    isLoading.value = true;
    hasMore.value = true;
    _lastDocument = null;
    transactions.clear();

    await _fetchData();
    isLoading.value = false;
  }

  Future<void> loadNextPage() async {
    if (isFetchingMore.value || !hasMore.value) return;

    isFetchingMore.value = true;
    await _fetchData();
    isFetchingMore.value = false;
  }

  Future<void> _fetchData() async {
    try {
      if (!dbRefs.isAuthenticated) {
        await dbRefs.waitForInitialization();
      }

      Query query = dbRefs.transactionsRef.orderBy('created_at', descending: true).limit(_limit);

      // Filter by Status
      if (selectedStatus.value != 'All') {
        query = query.where('status', isEqualTo: selectedStatus.value.toLowerCase());
      }

      // Pagination
      if (_lastDocument != null) {
        query = query.startAfterDocument(_lastDocument!);
      }

      final snapshot = await query.get();

      if (snapshot.docs.length < _limit) {
        hasMore.value = false;
      }

      if (snapshot.docs.isNotEmpty) {
        _lastDocument = snapshot.docs.last;

        List<TransactionModel> newTransactions = [];
        Set<String> userIdsToFetch = {};
        Set<String> invoiceIdsToFetch = {};

        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;

          // Client-side Search Logic using the reactive string variable
          if (searchQuery.value.isNotEmpty) {
            final refId = data['reference_id']?.toString().toLowerCase() ?? '';
            final id = doc.id.toLowerCase();
            final term = searchQuery.value.toLowerCase();
            if (!refId.contains(term) && !id.contains(term)) continue;
          }

          final transaction = TransactionModel.fromFirestore(doc);
          newTransactions.add(transaction);

          if (transaction.userId.isNotEmpty && !userMap.containsKey(transaction.userId)) {
            userIdsToFetch.add(transaction.userId);
          }
          if (transaction.invoiceId != null && !invoiceMap.containsKey(transaction.invoiceId)) {
            invoiceIdsToFetch.add(transaction.invoiceId!);
          }
        }

        if (newTransactions.isNotEmpty) {
          await Future.wait([
            _fetchUsers(userIdsToFetch),
            _fetchInvoices(invoiceIdsToFetch),
          ]);
          transactions.addAll(newTransactions);
        }
      } else {
        // Handle empty result on initial load
        if (_lastDocument == null) {
          transactions.clear();
        }
      }
    } catch (e) {
      debugPrint("Error fetching transactions: $e");
    }
  }

  Future<void> _fetchUsers(Set<String> userIds) async {
    if (userIds.isEmpty) return;
    try {
      final chunks = _chunkList(userIds.toList(), 10);
      for (var chunk in chunks) {
        final snap = await FirebaseFirestore.instance.collection('users').where(FieldPath.documentId, whereIn: chunk).get();
        for (var doc in snap.docs) {
          userMap[doc.id] = UserModel.fromFirestore(doc);
        }
      }
    } catch (e) {
      debugPrint("Error fetching users: $e");
    }
  }

  Future<void> _fetchInvoices(Set<String> invoiceIds) async {
    if (invoiceIds.isEmpty) return;
    try {
      final chunks = _chunkList(invoiceIds.toList(), 10);
      for (var chunk in chunks) {
        final snap = await dbRefs.institutionInvoicesRef.where(FieldPath.documentId, whereIn: chunk).get();
        for (var doc in snap.docs) {
          invoiceMap[doc.id] = InstitutionInvoiceModel.fromFirestore(doc);
        }
      }
    } catch (e) {
      debugPrint("Error fetching invoices: $e");
    }
  }

  List<List<T>> _chunkList<T>(List<T> list, int chunkSize) {
    List<List<T>> chunks = [];
    for (int i = 0; i < list.length; i += chunkSize) {
      int end = (i + chunkSize < list.length) ? i + chunkSize : list.length;
      chunks.add(list.sublist(i, end));
    }
    return chunks;
  }

  // --- Event Handlers ---

  // Replaced onSearchChanged/Debounce with this direct method
  void handleSearch(String val) {
    searchQuery.value = val.trim();
    initialLoad();
  }

  void onStatusChanged(String? val) {
    if (val != null) {
      selectedStatus.value = val;
      initialLoad();
    }
  }

  // --- Approval / Rejection Logic ---
  Future<void> processTransaction(BuildContext context, String txId, String schoolId, bool approve) async {
    try {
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

      if (context.mounted) Navigator.of(context, rootNavigator: true).pop();

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        if (context.mounted) {
          approve ? AppSnackbar.success(context, "Transaction approved successfully") : AppSnackbar.info(context, "Transaction rejected");
        }
        // Refresh data to show new status
        initialLoad();
      } else {
        throw data['message'] ?? "Unknown error";
      }
    } catch (e) {
      if (context.mounted && Navigator.canPop(context)) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    }
  }

  Future<void> verifyTransaction(BuildContext context, TransactionModel transaction) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );

      HttpsCallable? callable;

      switch (transaction.gateway) {
        case 'midtrans':
          callable = verifyAndFinalizeMidtransPayment;
          break;
        case 'paypal':
          callable = verifyAndFinalizePaypalPayment;
          break;
        case 'paystack':
          callable = verifyAndFinalizePaystackPayment;
          break;
        case 'stripe':
          callable = verifyAndFinalizeStripePayment;
          break;
        case 'xendit':
          callable = verifyAndFinalizeXenditPayment;
          break;
        default:
          throw "Verification not supported for ${transaction.gateway}";
      }

      // Most verification functions expect the transaction ID or Order ID
      final payload = {
        'schoolId': transaction.schoolId,
        'order_id': transaction.referenceId, // Gateway Order ID
      };

      final result = await callable.call(payload);

      if (context.mounted) Navigator.of(context, rootNavigator: true).pop(); // Close Loading

      final data = result.data as Map<String, dynamic>;

      if (data['success'] == true) {
        if (context.mounted) {
          // Check if status actually changed
          final newStatus = data['status'] ?? 'pending';
          if (newStatus == 'succeeded' || newStatus == 'paid') {
            AppSnackbar.success(context, "Payment verified: Paid");
          } else {
            AppSnackbar.info(context, "Payment verified: ${newStatus.toString().toUpperCase()}");
          }
        }
        initialLoad(); // Refresh list
      } else {
        throw data['message'] ?? data['error'] ?? "Verification failed";
      }
    } catch (e) {
      if (context.mounted && Navigator.canPop(context)) {
        Navigator.of(context, rootNavigator: true).pop(); // Close Loading if error
      }
      if (context.mounted) {
        AppSnackbar.error(context, "Error: $e");
      }
    }
  }
}
