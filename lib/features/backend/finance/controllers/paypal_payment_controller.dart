// controllers/paypal_payment_controller.dart
import 'package:get/get.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import '../controllers/payment_controller.dart';

class PaypalPaymentController extends GetxController {
  final PaymentController paymentCtrl;
  PaypalPaymentController({required this.paymentCtrl});

  final user = Get.find<UserController>().userData;
  final dbRefs = Get.find<FirestoreReferences>();

  final RxBool isLoading = true.obs;
  final RxString errorMessage = ''.obs;
  final RxBool paymentSuccess = false.obs;
  final RxBool paymentCancelled = false.obs;

  final RxString approvalUrl = ''.obs; // BARU: untuk WebView
  final RxString currentOrderId = ''.obs; // BARU: simpan order_id lokal

  final functions = FirebaseFunctions.instanceFor(region: 'asia-southeast2');

  @override
  void onInit() {
    super.onInit();
    _initializePayPal();
  }

  Future<void> _initializePayPal() async {
    try {
      isLoading.value = true;
      errorMessage.value = '';

      final schoolId = dbRefs.schoolId.value;
      final userId = user.value?.id ?? 'anonymous';

      if (schoolId == null) throw Exception("School ID tidak ditemukan");

      final orderId = paymentCtrl.invoiceId.value ?? 'INV-${DateTime.now().millisecondsSinceEpoch}';
      currentOrderId.value = orderId;

      // LANGSUNG BUAT ORDER + DAPATKAN APPROVAL URL (untuk WebView)
      final result = await functions.httpsCallable('createPayPalPayment').call({
        'schoolId': schoolId,
        'userId': userId,
        'amount': paymentCtrl.amount.value.toStringAsFixed(2),
        'currency': paymentCtrl.currency.value,
        'description': paymentCtrl.description.value,
        'order_id': orderId,
        'category': 'tuition',
      });

      if (!result.data['success']) {
        throw Exception(result.data['error'] ?? 'Gagal membuat pembayaran');
      }

      approvalUrl.value = result.data['approvalUrl'];
      print('Approval URL siap: ${approvalUrl.value}');
    } catch (e, s) {
      print('PayPal Init Error: $e\n$s');
      errorMessage.value = e.toString().replaceFirst('Exception: ', '');
    } finally {
      isLoading.value = false;
    }
  }

  // Dipanggil dari WebView saat success
  Future<void> onPaymentApproved() async {
    await capturePayment();
  }

  // Dipanggil dari WebView saat cancel
  void onPaymentCancelled() {
    paymentCancelled.value = true;
  }

  Future<void> capturePayment() async {
    try {
      isLoading.value = true;
      final result = await functions.httpsCallable('paypalCaptureOrder').call({
        'schoolId': dbRefs.schoolId.value,
        'orderID': currentOrderId.value, // pakai order_id lokal
      });

      if (result.data['success'] == true) {
        paymentSuccess.value = true;
      } else {
        throw Exception(result.data['error'] ?? 'Capture failed');
      }
    } catch (e, s) {
      print('Capture Error: $e\n$s');
      errorMessage.value = "Pembayaran gagal: ${e.toString()}";
    } finally {
      isLoading.value = false;
    }
  }

  void retry() {
    errorMessage.value = '';
    paymentSuccess.value = false;
    paymentCancelled.value = false;
    approvalUrl.value = '';
    _initializePayPal();
  }
}
