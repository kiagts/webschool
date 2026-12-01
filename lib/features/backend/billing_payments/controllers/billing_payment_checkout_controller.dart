import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/payment/bank_transfer/bank_transfer_payment_screen.dart';
import 'package:skulhub/features/backend/payment/midtrans/midtrans_payment_screen.dart';
import 'package:skulhub/features/backend/payment/offline/offline_payment_screen.dart';
import 'package:skulhub/features/backend/payment/paypal/paypal_payment_screen.dart';
import 'package:skulhub/features/backend/payment/paystack/paystack_payment_screen.dart';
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

  // NEW: Argument for resuming
  final TransactionModel? resumedTransaction;

  BillingPaymentCheckoutController({
    required this.invoice,
    required this.student,
    required this.amountToPay,
    this.resumedTransaction,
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

    // NEW: If we are resuming, pre-select the gateway
    if (resumedTransaction != null) {
      selectedGateway.value = resumedTransaction!.gateway;
    }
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

    final gateway = selectedGateway.value!;

    // --- CHECK AVAILABILITY BEFORE CREATING TRANSACTION ---
    if (!_isGatewayAvailable(gateway)) {
      AppSnackbar.error(context, "The selected payment method is currently unavailable.");
      return;
    }
    // -----------------------------------------------------

    isProcessing.value = true;

    try {
      // STEP 1: Ensure the "Ledger" (InvoicePaymentModel) exists
      // We need this ID to link the transaction to the correct balance sheet.
      final String invoicePaymentId = await _getOrCreateInvoicePaymentSummary();

      // STEP 2: Determine Transaction Reference
      String? transactionRef;

      // A. Check if explicit resume (NEW LOGIC)
      if (resumedTransaction != null && resumedTransaction!.gateway == gateway) {
        // If user is resuming and hasn't changed the gateway, use the existing ID
        transactionRef = resumedTransaction!.id;
        debugPrint("Explicitly resuming transaction: $transactionRef");
      }
      // B. Smart Resume (ORIGINAL LOGIC) - Check if a pending transaction already exists
      else {
        transactionRef = await _findExistingPendingTransaction(gateway, invoicePaymentId);
      }

      // STEP 3: If not found (or expired), create a NEW Pending Transaction
      transactionRef ??= await _createPendingTransaction(gateway, invoicePaymentId);

      // STEP 4: TRAFFIC COP - Route to the specific screen
      if (!context.mounted) return;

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

      case 'midtrans':
        nextScreen = MidtransPaymentScreen(
          invoice: invoice,
          student: student,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
        );
        break;

      case 'paystack':
        nextScreen = PaystackPaymentScreen(
          invoice: invoice,
          student: student,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
        );
        break;
      case 'bank_transfer':
        // Double check config (though caught by _isGatewayAvailable now)
        if (gatewaySettings.value?.bankAccounts.isEmpty ?? true) {
          AppSnackbar.error(context, "No bank accounts configured for this school.");
          return;
        }

        nextScreen = BankTransferPaymentScreen(
          invoice: invoice,
          amount: amountToPay,
          transactionRef: transactionRef,
          invoicePaymentId: invoicePaymentId,
          bankAccounts: gatewaySettings.value!.bankAccounts,
        );
        break;

      case 'offline':
        nextScreen = OfflinePaymentScreen(
          invoice: invoice,
          transactionId: transactionRef,
        );
        break;

      default:
        AppSnackbar.error(context, "Payment method $gateway not implemented yet.");
        return;
    }

    // Navigate using standard Navigator to keep it detached from main routes
    Navigator.of(context).push(MaterialPageRoute(builder: (context) => nextScreen)).then((result) {
      // Handle return (e.g., if payment succeeded immediately)
      if (result == true) {
        Navigator.of(context).pop(true);
        AppSnackbar.success(context, "Payment processing initiated");
      }
    });
  }

  // --- VALIDATION HELPER ---

  /// Checks if the selected gateway is properly configured in settings.
  bool _isGatewayAvailable(String gateway) {
    final settings = gatewaySettings.value;
    if (settings == null) return false;

    switch (gateway) {
      case 'bank_transfer':
        return settings.bankAccounts.isNotEmpty;

      // TODO: Map these to your specific booleans in PaymentGatewaySettingsModel
      // Example:
      // case 'stripe': return settings.isStripeEnabled;
      // case 'xendit': return settings.isXenditEnabled;

      case 'offline':
        return true;

      default:
        // Default to true to avoid blocking unless explicitly disabled in model
        return true;
    }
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
      'sender_id': userController.userData.value?.id,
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
