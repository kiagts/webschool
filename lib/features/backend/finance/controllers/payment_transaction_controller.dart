import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/cloud_function_reference.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/loading_animation_widget.dart';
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

  // Client-side search query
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

        for (var doc in snapshot.docs) {
          final data = doc.data() as Map<String, dynamic>;

          // Client-side Search Logic
          if (searchQuery.value.isNotEmpty) {
            final refId = data['reference_id']?.toString().toLowerCase() ?? '';
            final id = doc.id.toLowerCase();
            final term = searchQuery.value.toLowerCase();
            if (!refId.contains(term) && !id.contains(term)) continue;
          }

          newTransactions.add(TransactionModel.fromFirestore(doc));
        }

        if (newTransactions.isNotEmpty) {
          // Optimized fetch for related data
          await _fetchRelatedData(newTransactions);
          transactions.addAll(newTransactions);
        }
      } else {
        if (_lastDocument == null) {
          transactions.clear();
        }
      }
    } catch (e) {
      debugPrint("Error fetching transactions: $e");
    }
  }

  /// Optimized method to fetch Users and Invoices using batched 'whereIn' queries
  Future<void> _fetchRelatedData(List<TransactionModel> txs) async {
    // 1. Identify IDs that are not yet in our local maps
    final userIds = txs.map((e) => e.userId).where((id) => id.isNotEmpty && !userMap.containsKey(id)).toSet().toList();

    final invoiceIds = txs.map((e) => e.invoiceId).where((id) => id != null && id.isNotEmpty && !invoiceMap.containsKey(id)).toSet().toList();

    // 2. Batch Fetch Users
    if (userIds.isNotEmpty) {
      try {
        final users = await FirebaseService.getItemsByListId<UserModel>(
          collectionRef: FirebaseFirestore.instance.collection('users'), // Using raw collection to match previous logic
          listIds: userIds,
          fromFirestore: (doc) => UserModel.fromFirestore(doc),
        );

        for (var user in users) {
          userMap[user.id ?? 'xxx'] = user;
        }
      } catch (e) {
        debugPrint("Error fetching related users: $e");
      }
    }

    // 3. Batch Fetch Invoices
    if (invoiceIds.isNotEmpty) {
      try {
        final invoices = await FirebaseService.getItemsByListId<InstitutionInvoiceModel>(
          collectionRef: dbRefs.institutionInvoicesRef,
          listIds: invoiceIds,
          fromFirestore: (doc) => InstitutionInvoiceModel.fromFirestore(doc),
        );

        for (var invoice in invoices) {
          invoiceMap[invoice.id] = invoice;
        }
      } catch (e) {
        debugPrint("Error fetching related invoices: $e");
      }
    }
  }

  // --- Event Handlers ---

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

  // --- Actions ---

  Future<void> processTransaction(BuildContext context, String txId, String schoolId, bool approve) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: LoadingAnimationWidget()),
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

        // Update local state to reflect change without full reload if possible,
        // otherwise reload.
        final index = transactions.indexWhere((t) => t.id == txId);
        if (index != -1) {
          transactions[index] = transactions[index].copyWith(
            status: approve ? TransactionStatus.succeeded : TransactionStatus.failed,
            completedAt: Timestamp.now(),
          );
        }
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

  // Returns the updated model on success, null on failure
  Future<TransactionModel?> verifyTransaction(BuildContext context, TransactionModel transaction) async {
    // 0. Handle Offline Gateway explicitly
    if (transaction.gateway == 'offline') {
      return verifyOfflinePaymentData(context, transaction);
    }

    // 1. Show Loading Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: LoadingAnimationWidget()),
    );

    try {
      HttpsCallable? callable;

      // 2. Determine Gateway Function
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
          throw "Verification not supported for gateway: ${transaction.gateway}";
      }

      final payload = {'schoolId': transaction.schoolId, 'order_id': transaction.id};

      final result = await callable.call(payload);
      final data = result.data as Map<String, dynamic>;

      // 3. CLOSE DIALOG (Success Path)
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      // 4. Handle Response
      if (data['success'] == true) {
        if (context.mounted) {
          AppSnackbar.success(context, "Payment Verified Successfully");
        }

        // Create updated model locally
        final updatedTransaction = transaction.copyWith(
          status: TransactionStatus.succeeded,
          completedAt: Timestamp.now(),
        );

        // Update Controller List
        final index = transactions.indexWhere((t) => t.id == transaction.id);
        if (index != -1) {
          transactions[index] = updatedTransaction;
        }

        return updatedTransaction;
      } else {
        throw data['message'] ?? data['error'] ?? "Verification returned false";
      }
    } catch (e) {
      print("Verification Error: $e");
      if (context.mounted) {
        if (Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        AppSnackbar.error(context, "Verification Failed: $e");
      }
      return null;
    }
  }

  // UPDATED: Now returns Future<TransactionModel?> to match verifyTransaction signature
  Future<TransactionModel?> verifyOfflinePaymentData(BuildContext context, TransactionModel transaction) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: LoadingAnimationWidget()),
      );

      // 1. Call Cloud Function
      final HttpsCallable callable = verifyOfflinePayment;

      final result = await callable.call({
        'transactionId': transaction.id,
        'schoolId': transaction.schoolId,
      });

      final data = result.data as Map<dynamic, dynamic>;

      // Close Loading
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }

      if (data['success'] == true) {
        // 2. Prepare Local Update for Instant UI Feedback
        final Map<String, dynamic> updatedMetadata = Map.from(transaction.gatewayMetadata);

        updatedMetadata['digital_signature'] = data['signature'];
        updatedMetadata['verified_by'] = data['verifiedBy'];
        updatedMetadata['verified_at'] = data['verifiedAt'];
        updatedMetadata['verification_method'] = 'cloud_secure_sha256';

        final updatedTransaction = transaction.copyWith(
          status: TransactionStatus.succeeded,
          gatewayMetadata: updatedMetadata,
          completedAt: Timestamp.now(),
        );

        // 3. Update Local List
        final index = transactions.indexWhere((t) => t.id == transaction.id);
        if (index != -1) {
          transactions[index] = updatedTransaction;
          transactions.refresh();
        }

        if (context.mounted) {
          AppSnackbar.success(context, "Payment Signed & Verified (Cloud Secured)");
        }

        return updatedTransaction;
      } else {
        throw data['message'] ?? "Verification failed";
      }
    } catch (e) {
      debugPrint("Cloud Verification Error: $e");
      if (context.mounted) {
        // If loading is still open, close it
        if (Navigator.of(context, rootNavigator: true).canPop()) {
          Navigator.of(context, rootNavigator: true).pop();
        }
        AppSnackbar.error(context, "Verification Failed: $e");
      }
      return null;
    }
  }
}
