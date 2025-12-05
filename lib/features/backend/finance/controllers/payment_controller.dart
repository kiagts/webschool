// controllers/payment_controller.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/finance/payment_gateway_setting_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class PaymentController extends GetxController {
  // Payment details
  final RxDouble amount = 0.0.obs;
  final RxString currency = 'USD'.obs;
  final RxString description = ''.obs;
  final invoiceId = RxnString();
  final studentId = RxnString();
  final RxMap<String, dynamic> metadata = <String, dynamic>{}.obs;

  // Selected gateway
  final RxString selectedGateway = ''.obs;

  // Gateway list
  final RxBool isLoadingGateways = true.obs;
  final RxList<String> activeGateways = <String>[].obs;
  final RxString gatewayError = ''.obs;

  late final DocumentReference _settingsRef;

  @override
  void onInit() {
    super.onInit();
    final dbRefs = Get.find<FirestoreReferences>();
    _settingsRef = dbRefs.settingRef.collection('settings').doc('payment_gateways');
    loadPaymentGateways(); // Auto-load when controller created
  }

  /// Initialize payment session
  void initialize({
    required double amount,
    required String description,
    String currency = 'USD',
    String? invoiceId,
    String? studentId,
    Map<String, dynamic>? metadata,
  }) {
    this.amount.value = amount;
    this.currency.value = currency;
    this.description.value = description;
    this.invoiceId.value = invoiceId;
    this.studentId.value = studentId;
    if (metadata != null) this.metadata.assignAll(metadata);
    selectedGateway.value = '';
  }

  /// Load active gateways from Firestore
  Future<void> loadPaymentGateways() async {
    try {
      isLoadingGateways.value = true;
      gatewayError.value = '';

      final doc = await _settingsRef.get();
      final model = doc.exists ? PaymentGatewaySettingsModel.fromFirestore(doc) : PaymentGatewaySettingsModel();

      activeGateways.assignAll(model.activeGateways);
    } catch (e) {
      gatewayError.value = 'Gagal memuat metode pembayaran';
    } finally {
      isLoadingGateways.value = false;
    }
  }

  void selectGateway(String gateway) {
    selectedGateway.value = gateway;
  }

  String get formattedAmount => amount.value > 0 ? AppHelper.formatCurrency(amount.value, currency.value) : 'Rp 0';

  bool get isValid => amount.value > 0 && description.value.isNotEmpty;

  @override
  void onClose() {
    // Optional: clear data when payment flow ends
    super.onClose();
  }
}
