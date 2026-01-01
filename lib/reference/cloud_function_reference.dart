import 'package:cloud_functions/cloud_functions.dart';

const String region = 'asia-southeast2';
//If u use default database not region, just change "instanceFor(region: region)" to "instance";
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
HttpsCallable checkInvoiceStatus = FirebaseFunctions.instanceFor(region: region).httpsCallable('checkInvoiceStatus');

//MIDTRANS
HttpsCallable midtransCreateTransactionRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('midtransCreateTransactionRequest');
HttpsCallable verifyAndFinalizeMidtransPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizeMidtransPayment');

//PAYPAL
// 1. Create Order (Initiate Payment)
HttpsCallable paypalCreateOrderRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('paypalCreateOrderRequest');
// 2. Finalize/Capture Order (Verify Payment)
HttpsCallable verifyAndFinalizePaypalPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizePaypalPayment');
// 3. Check Status (Optional, for manual checks)
HttpsCallable checkPaypalPaymentStatus = FirebaseFunctions.instanceFor(region: region).httpsCallable('checkPaypalPaymentStatus');

//PAYSTACK
HttpsCallable paystackCreateTransactionRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('paystackCreateTransactionRequest');
HttpsCallable verifyAndFinalizePaystackPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizePaystackPayment');

// BANK TRANSFER (Manual)
HttpsCallable bankTransferSubmitPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('bankTransferSubmitPayment');
HttpsCallable approveBankTransfer = FirebaseFunctions.instanceFor(region: region).httpsCallable('approveBankTransfer');
HttpsCallable rejectBankTransfer = FirebaseFunctions.instanceFor(region: region).httpsCallable('rejectBankTransfer');
