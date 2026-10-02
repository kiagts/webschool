import 'package:cloud_functions/cloud_functions.dart';

const String region = 'asia-southeast2';

// Ini adalah hash unik server Cloud Run Anda (berdasarkan URL yang berhasil sebelumnya)
// Pastikan semua fungsi di Cloud Run Anda menggunakan hash yang sama.
const String cloudRunHash = '7hdfb6esgq-et';

// Fungsi bantuan agar kode tetap bersih dan otomatis mengonversi nama fungsi menjadi URL
HttpsCallable createDirectCallable(String functionName) {
  // Cloud Run selalu mengubah nama service menjadi huruf kecil semua
  final String formattedName = functionName.toLowerCase();
  final String url = 'https://$formattedName-$cloudRunHash.a.run.app/';

  return FirebaseFunctions.instanceFor(region: region).httpsCallableFromUrl(
    url,
    // Menambahkan timeout seragam 60 detik untuk mencegah koneksi terputus tiba-tiba
    options: HttpsCallableOptions(timeout: const Duration(seconds: 60)),
  );
}

// ============================================================================
// CORE FUNCTIONS
// ============================================================================
HttpsCallable sendTopicNotification = createDirectCallable('sendTopicNotification');
HttpsCallable sendMultipleNotification = createDirectCallable('sendMultipleNotification');
HttpsCallable getCurrentTime = createDirectCallable('getCurrentTime');
HttpsCallable addAuthUser = createDirectCallable('addAuthUser');
HttpsCallable updateAuthUserEmail = createDirectCallable('updateAuthUserEmail');
HttpsCallable updateAuthUserPassword = createDirectCallable('updateAuthUserPassword');
HttpsCallable getUserByPhone = createDirectCallable('getAuthUserByPhoneNumber');
HttpsCallable encryptDataCloud = createDirectCallable('encryptData');
HttpsCallable decryptDataCloud = createDirectCallable('decryptData');

HttpsCallable deleteAllUthUser = createDirectCallable('deleteAllAuthUsers');
HttpsCallable setInstitutionInvoiceTargets = createDirectCallable('setInstitutionInvoiceTargets');

// ============================================================================
// PAYMENTS
// ============================================================================

// STRIPE
HttpsCallable stripePaymentIntentRequest = createDirectCallable('stripePaymentIntentRequest');
HttpsCallable verifyAndFinalizeStripePayment = createDirectCallable('verifyAndFinalizeStripePayment');

// XENDIT
HttpsCallable createXenditInvoice = createDirectCallable('createXenditInvoice');
HttpsCallable verifyAndFinalizeXenditPayment = createDirectCallable('verifyAndFinalizeXenditPayment');

// MIDTRANS
HttpsCallable midtransCreateTransactionRequest = createDirectCallable('midtransCreateTransactionRequest');
HttpsCallable verifyAndFinalizeMidtransPayment = createDirectCallable('verifyAndFinalizeMidtransPayment');

// PAYPAL
HttpsCallable paypalCreateOrderRequest = createDirectCallable('paypalCreateOrderRequest');
HttpsCallable verifyAndFinalizePaypalPayment = createDirectCallable('verifyAndFinalizePaypalPayment');

// PAYSTACK
HttpsCallable paystackCreateTransactionRequest = createDirectCallable('paystackCreateTransactionRequest');
HttpsCallable verifyAndFinalizePaystackPayment = createDirectCallable('verifyAndFinalizePaystackPayment');

// BANK TRANSFER (Manual)
HttpsCallable bankTransferSubmitPayment = createDirectCallable('bankTransferSubmitPayment');
HttpsCallable approveBankTransfer = createDirectCallable('approveBankTransfer');
HttpsCallable rejectBankTransfer = createDirectCallable('rejectBankTransfer');

HttpsCallable verifyOfflinePayment = createDirectCallable('verifyOfflinePayment');

// ============================================================================
// GLOBAL PAYMENTS (Subscription, Top-Up, Competition, dll)
// ============================================================================

// GLOBAL MIDTRANS
HttpsCallable globalMidtransCreateTransactionRequest = createDirectCallable('globalMidtransCreateTransactionRequest');
HttpsCallable globalVerifyAndFinalizeMidtransPayment = createDirectCallable('globalVerifyAndFinalizeMidtransPayment');

// Ewallets
HttpsCallable globalEwalletPayTransactionRequest = createDirectCallable('globalEwalletPayTransactionRequest');

// GLOBAL BANK TRANSFER (Manual)
HttpsCallable globalBankTransferSubmitPayment = createDirectCallable('globalBankTransferSubmitPayment');
HttpsCallable globalApproveBankTransfer = createDirectCallable('globalApproveBankTransfer');
HttpsCallable globalRejectBankTransfer = createDirectCallable('globalRejectBankTransfer');
