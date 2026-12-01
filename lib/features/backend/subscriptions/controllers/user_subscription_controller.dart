import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/package/package_model.dart';
import 'package:skulhub/models/user/user_subscription_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class UserSubscriptionController extends GetxController {
  final isLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;

  final subscriptionData = Rxn<UserSubscriptionModel>();
  final transactions = <GlobalTransactionModel>[].obs;
  final packages = <PackageModel>[].obs;

  final dbRefs = FirestoreReferences.instance;
  final String userId;

  DocumentSnapshot? _lastDocument;
  final int _limit = 10;

  UserSubscriptionController({required this.userId});

  @override
  void onInit() {
    super.onInit();
    fetchData();
  }

  Future<void> fetchData() async {
    isLoading.value = true;

    // 🔹 1. Refresh data UserModel terbaru dari Firestore
    final userController = Get.find<UserController>();
    await userController.initData();

    // 🔹 2. Ambil data langganan langsung dari UserModel (Instan di memori)
    _fetchActiveSubscription();

    // 🔹 3. Ambil Daftar Paket
    await _fetchPackages();

    // 🔹 4. Ambil Riwayat Transaksi
    await _fetchInitialTransactions();

    isLoading.value = false;
  }

  /// 🔹 Mengambil detail langganan langsung dari UserModel (Tanpa query ke koleksi Firestore)
  void _fetchActiveSubscription() {
    final userController = Get.find<UserController>();
    final user = userController.userData.value;

    if (user == null) return;

    final isPremium = user.isPremiumActive;
    final subDetails = user.subscriptionDetails;

    subscriptionData.value = UserSubscriptionModel(
      id: user.activeSubscriptionId ?? 'user_model_sub',
      userId: user.id ?? '',
      schoolId: user.schoolId, // 🔹 Otomatis dari user.schoolId
      packageId: subDetails?.packageId, // 🔹 ID Paket langsung dari UserModel
      packageName: subDetails?.packageName ?? (isPremium ? 'Premium Plan' : 'Free Plan'),
      tier: user.subscriptionTier,
      status: isPremium ? SubscriptionStatus.active : SubscriptionStatus.expired,
      currentPeriodStart: subDetails?.startDate ?? Timestamp.now(),
      currentPeriodEnd: user.subscriptionEndDate ?? Timestamp.now(),
      grantedBy: 'system',
      createdAt: Timestamp.now(),
      updatedAt: Timestamp.now(),
    );
  }

  Future<void> _fetchPackages() async {
    try {
      final pkgSnapshot = await dbRefs.packageRef.get();
      final fetchedPackages = pkgSnapshot.docs.map((doc) => PackageModel.fromFirestore(doc)).toList();

      final freeTier = PackageModel(
        id: 'free',
        name: 'Free Tier',
        description: 'Akses dasar ke fitur-fitur esensial',
        price: 0.0,
        discountPrice: 0.0,
        durationDays: 0,
        isPopular: false,
        features: [
          Feature(name: 'Basic academic tracking', enable: true),
          Feature(name: 'Community forum access', enable: true),
          Feature(name: 'Advanced analytics', enable: false),
          Feature(name: 'Priority support', enable: false),
        ],
      );

      packages.assignAll([freeTier, ...fetchedPackages]);
    } catch (e) {
      debugPrint("❌ Error fetching packages: $e");
    }
  }

  Future<void> _fetchInitialTransactions() async {
    hasMore.value = true;
    _lastDocument = null;
    transactions.clear();

    try {
      Query query = dbRefs.globalTransactionsRef.where('user_id', isEqualTo: userId).where('category', isEqualTo: GlobalTransactionCategory.subscription.name).orderBy('created_at', descending: true).limit(_limit);

      final transSnapshot = await query.get();

      if (transSnapshot.docs.isNotEmpty) {
        _lastDocument = transSnapshot.docs.last;
        transactions.assignAll(transSnapshot.docs.map((doc) => GlobalTransactionModel.fromFirestore(doc)).toList());

        if (transSnapshot.docs.length < _limit) {
          hasMore.value = false;
        }
      } else {
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint("❌ Error fetching transactions: $e");
      hasMore.value = false;
    }
  }

  Future<void> fetchMoreTransactions() async {
    if (isFetchingMore.value || !hasMore.value || _lastDocument == null) return;

    isFetchingMore.value = true;
    try {
      Query query = dbRefs.globalTransactionsRef.where('user_id', isEqualTo: userId).where('category', isEqualTo: GlobalTransactionCategory.subscription.name).orderBy('created_at', descending: true).startAfterDocument(_lastDocument!).limit(_limit);

      final transSnapshot = await query.get();

      if (transSnapshot.docs.isNotEmpty) {
        _lastDocument = transSnapshot.docs.last;
        transactions.addAll(transSnapshot.docs.map((doc) => GlobalTransactionModel.fromFirestore(doc)).toList());

        if (transSnapshot.docs.length < _limit) {
          hasMore.value = false;
        }
      } else {
        hasMore.value = false;
      }
    } catch (e) {
      debugPrint("❌ Error fetching more transactions: $e");
    } finally {
      isFetchingMore.value = false;
    }
  }

  void selectPackage(PackageModel pkg) {
    debugPrint("User selected package: ${pkg.name}");
  }
}
