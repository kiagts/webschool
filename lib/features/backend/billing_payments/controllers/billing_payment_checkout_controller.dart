import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/payment/midtrans/midtrans_payment_screen.dart';
import 'package:skulhub/features/backend/payment/paypal/paypal_payment_screen.dart';
import 'package:skulhub/features/backend/payment/stripe/stripe_payment_screen.dart';
import 'package:skulhub/features/backend/payment/xendit/xendit_payment_screen.dart';
import 'package:skulhub/models/finance/institution_invoice_model.dart';
import 'package:skulhub/models/finance/invoice_payment_model.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/models/finance/transaction_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class BillingPaymentCheckoutController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  // --- Arguments ---
  final InstitutionInvoiceModel invoice;
  final UserModel student;
  final double amountToPay;

  BillingPaymentCheckoutController({
    required this.invoice,
    required this.student,
    required this.amountToPay,
  });

  // --- State ---
  final isLoading = true.obs;
  final isProcessing = false.obs;

  // Selected Gateway Code (e.g., 'xendit', 'stripe', 'bank_transfer')
  final selectedGateway = Rxn<String>();

  // Settings fetched from Firestore
  final gatewaySettings = Rxn<PaymentGatewaySettingsModel>();

  @override
  void onInit() {
    super.onInit();
    _fetchGatewaySettings();
  }

  /// Fetches the school's payment configuration
  Future<void> _fetchGatewaySettings() async {
    isLoading.value = true;
    try {
      final docSnap = await dbRefs.settingRef.collection('settings').doc('payment_gateways').get();
      if (docSnap.exists) {
        gatewaySettings.value = PaymentGatewaySettingsModel.fromFirestore(docSnap);
      } else {
        gatewaySettings.value = PaymentGatewaySettingsModel(); // Default empty
      }
    } catch (e) {
      debugPrint("Error fetching gateway settings: $e");
      gatewaySettings.value = PaymentGatewaySettingsModel();
    } finally {
      isLoading.value = false;
    }
  }

  void selectGateway(String gatewayCode) {
    selectedGateway.value = gatewayCode;
  }

  /// Main entry point when user clicks "Confirm Payment"
  Future<void> processPayment(BuildContext context) async {
    if (selectedGateway.value == null) {
      AppSnackbar.error(context, "Please select a payment method");
      return;
    }

    isProcessing.value = true;

    try {
      final gateway = selectedGateway.value!;

      // STEP 1: Ensure the "Ledger" (InvoicePaymentModel) exists
      // We need this ID to link the transaction to the correct balance sheet.
      final String invoicePaymentId = await _getOrCreateInvoicePaymentSummary();

      // STEP 2: Smart Resume - Check if a pending transaction already exists
      String? transactionRef = await _findExistingPendingTransaction(gateway, invoicePaymentId);

      // STEP 3: If not found (or expired), create a NEW Pending Transaction
      if (transactionRef == null) {
        transactionRef = await _createPendingTransaction(gateway, invoicePaymentId);
      } else {
        debugPrint("Resuming existing transaction: $transactionRef");
      }

      // STEP 4: TRAFFIC COP - Route to the specific screen
      if (!context.mounted) return;

      // UPDATED: Now passing invoicePaymentId to the routing logic
      _routeToPaymentScreen(context, gateway, transactionRef, invoicePaymentId);
    } catch (e) {
      AppSnackbar.error(context, "Initialization Failed: $e");
    } finally {
      isProcessing.value = false;
    }
  }

  // --- ROUTING LOGIC ---

  void _routeToPaymentScreen(BuildContext context, String gateway, String transactionRef, String invoicePaymentId) {
    Widget nextScreen = const SizedBox();

    switch (gateway) {
      case 'xendit':
        // UPDATED: Passing invoicePaymentId to XenditPaymentScreen
        nextScreen = XenditPaymentScreen(
          invoice: invoice,
          student: student,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
        );
        break;

      case 'stripe':
        nextScreen = StripePaymentScreen(
          invoice: invoice,
          student: student,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
        );
        break;
      case 'paypal':
        nextScreen = PaypalPaymentScreen(
          invoice: invoice,
          student: student,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
        );
        break;

      case 'bank_transfer':
        // nextScreen = ManualTransferScreen(
        //   invoice: invoice,
        //   amount: amountToPay,
        //   transactionRef: transactionRef,
        //   bankAccounts: gatewaySettings.value!.bankAccounts,
        // );
        break;

      case 'midtrans':
        nextScreen = MidtransPaymentScreen(
          invoice: invoice,
          student: student,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
        );
        break;

      /* case 'midtrans':
        nextScreen = MidtransPaymentScreen(...);
        break;
      case 'offline':
        nextScreen = OfflinePaymentScreen(...);
        break;
      */

      default:
        AppSnackbar.error(context, "Payment method $gateway not implemented yet.");
        return;
    }

    // Navigate using standard Navigator to keep it detached from main routes
    Navigator.of(context).push(MaterialPageRoute(builder: (context) => nextScreen)).then((result) {
      // Handle return (e.g., if payment succeeded immediately)
      if (result == true) {
        Navigator.of(context).pop();
        AppSnackbar.success(context, "Payment processing initiated");
      }
    });
  }

  // --- CORE DATA HELPERS ---

  /// Finds existing InvoicePayment for this student/invoice, or creates a new one.
  Future<String> _getOrCreateInvoicePaymentSummary() async {
    final query = await dbRefs.invoicePaymentsRef.where('invoice_id', isEqualTo: invoice.id).where('student_id', isEqualTo: student.id).limit(1).get();

    if (query.docs.isNotEmpty) {
      return query.docs.first.id;
    } else {
      // Create new Ledger
      final newDoc = dbRefs.invoicePaymentsRef.doc();
      final newSummary = InvoicePaymentModel(
        id: newDoc.id,
        schoolId: invoice.schoolId,
        invoiceId: invoice.id,
        studentId: student.id ?? 'xxx',
        totalAmountDue: invoice.amount,
        amountCollected: 0.0,
        currency: invoice.currency,
        status: InvoicePaymentStatus.unpaid,
        createdAt: Timestamp.now(),
        updatedAt: Timestamp.now(),
      );
      await newDoc.set(newSummary.toFirestore());
      return newDoc.id;
    }
  }

  /// Checks for a recent 'pending' transaction to resume.
  Future<String?> _findExistingPendingTransaction(String gateway, String invoicePaymentId) async {
    try {
      final query = await dbRefs.transactionsRef.where('invoice_payment_id', isEqualTo: invoicePaymentId).where('gateway', isEqualTo: gateway).where('status', isEqualTo: 'pending').orderBy('created_at', descending: true).limit(1).get();

      if (query.docs.isEmpty) return null;

      final doc = query.docs.first;
      TransactionModel tr = TransactionModel.fromFirestore(doc);
      final createdAt = (tr.createdAt).toDate();
      final now = DateTime.now();

      // Expire after 24 hours
      if (now.difference(createdAt).inHours > 24) {
        await doc.reference.update({'status': 'failed', 'description': 'Expired (Auto)'});
        return null;
      }

      return doc.id;
    } catch (e) {
      return null;
    }
  }

  /// Creates a 'pending' transaction record.
  Future<String> _createPendingTransaction(String gateway, String invoicePaymentId) async {
    final doc = dbRefs.transactionsRef.doc();

    await doc.set({
      'id': doc.id,
      'school_id': invoice.schoolId,
      'invoice_payment_id': invoicePaymentId, // Linked to Ledger
      'invoice_id': invoice.id,
      'user_id': student.id,
      'amount': amountToPay,
      'currency': invoice.currency,
      'type': 'income',
      'status': 'pending',
      'gateway': gateway,
      'created_at': FieldValue.serverTimestamp(),
      'description': 'Payment attempt via $gateway',
      'gateway_metadata': {}, // Empty init
    });

    return doc.id;
  }
}
