import 'package:cloud_functions/cloud_functions.dart';

const String region = 'asia-southeast2';
//If u use default database not region, just change "instanceFor(region: region)" to "instance";
HttpsCallable sendTopicNotification = FirebaseFunctions.instanceFor(region: region).httpsCallable('sendTopicNotification');
HttpsCallable sendMultipleNotification = FirebaseFunctions.instanceFor(region: region).httpsCallable('sendMultipleNotification');
HttpsCallable getCurrentTime = FirebaseFunctions.instanceFor(region: region).httpsCallable('getCurrentTime');
HttpsCallable addAuthUser = FirebaseFunctions.instanceFor(region: region).httpsCallable('addAuthUser');
HttpsCallable updateAuthUserEmail = FirebaseFunctions.instanceFor(region: region).httpsCallable('updateAuthUserEmail');
HttpsCallable updateAuthUserPassword = FirebaseFunctions.instanceFor(region: region).httpsCallable('updateAuthUserPassword');
HttpsCallable getUserByPhone = FirebaseFunctions.instanceFor(region: region).httpsCallable('getAuthUserByPhoneNumber');
HttpsCallable encryptDataCloud = FirebaseFunctions.instanceFor(region: region).httpsCallable('encryptData');
HttpsCallable decryptDataCloud = FirebaseFunctions.instanceFor(region: region).httpsCallable('decryptData');

HttpsCallable deleteAllUthUser = FirebaseFunctions.instanceFor(region: region).httpsCallable('deleteAllAuthUsers');

HttpsCallable setInstitutionInvoiceTargets = FirebaseFunctions.instanceFor(region: region).httpsCallable('setInstitutionInvoiceTargets');

//STRIPE
HttpsCallable stripePaymentIntentRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('stripePaymentIntentRequest');
HttpsCallable verifyAndFinalizeStripePayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizeStripePayment');

//XENDIT
HttpsCallable createXenditInvoice = FirebaseFunctions.instanceFor(region: region).httpsCallable('createXenditInvoice');
HttpsCallable verifyAndFinalizeXenditPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizeXenditPayment');

//MIDTRANS
HttpsCallable midtransCreateTransactionRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('midtransCreateTransactionRequest');
HttpsCallable verifyAndFinalizeMidtransPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizeMidtransPayment');

//PAYPAL
HttpsCallable paypalCreateOrderRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('paypalCreateOrderRequest');
HttpsCallable verifyAndFinalizePaypalPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizePaypalPayment');

//PAYSTACK
HttpsCallable paystackCreateTransactionRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('paystackCreateTransactionRequest');
HttpsCallable verifyAndFinalizePaystackPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizePaystackPayment');

// BANK TRANSFER (Manual)
HttpsCallable bankTransferSubmitPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('bankTransferSubmitPayment');
HttpsCallable approveBankTransfer = FirebaseFunctions.instanceFor(region: region).httpsCallable('approveBankTransfer');
HttpsCallable rejectBankTransfer = FirebaseFunctions.instanceFor(region: region).httpsCallable('rejectBankTransfer');

HttpsCallable verifyOfflinePayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyOfflinePayment');

// ============================================================================
// GLOBAL PAYMENTS (Subscription, Top-Up, Competition, dll)
// ============================================================================

// GLOBAL MIDTRANS
HttpsCallable globalMidtransCreateTransactionRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('globalMidtransCreateTransactionRequest');
HttpsCallable globalVerifyAndFinalizeMidtransPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('globalVerifyAndFinalizeMidtransPayment');

//Ewallets
HttpsCallable globalEwalletPayTransactionRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('globalEwalletPayTransactionRequest');

// GLOBAL BANK TRANSFER (Manual)
HttpsCallable globalBankTransferSubmitPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('globalBankTransferSubmitPayment');
HttpsCallable globalApproveBankTransfer = FirebaseFunctions.instanceFor(region: region).httpsCallable('globalApproveBankTransfer');
HttpsCallable globalRejectBankTransfer = FirebaseFunctions.instanceFor(region: region).httpsCallable('globalRejectBankTransfer');
