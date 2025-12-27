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

HttpsCallable stripePaymentIntentRequest = FirebaseFunctions.instanceFor(region: region).httpsCallable('stripePaymentIntentRequest');
HttpsCallable verifyAndFinalizeStripePayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('verifyAndFinalizeStripePayment');

HttpsCallable createXenditInvoice = FirebaseFunctions.instanceFor(region: region).httpsCallable('createXenditInvoice');

HttpsCallable createPayPalPayment = FirebaseFunctions.instanceFor(region: region).httpsCallable('createPayPalPayment');
HttpsCallable paypalCaptureOrder = FirebaseFunctions.instanceFor(region: region).httpsCallable('paypalCaptureOrder');
