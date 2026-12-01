import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/features/backend/global_finance/views/global_checkout_screen.dart';
import 'package:skulhub/features/backend/subscriptions/views/user_subscription_screen.dart';
import 'package:skulhub/models/finance/global_checkout_payload.dart';
import 'package:skulhub/models/finance/global_transaction_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/ebook/user_ebook_relation_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../views/public_ebook_reader_screen.dart';

class PublicEbookDetailController extends GetxController {
  final String ebookId;
  PublicEbookDetailController({required this.ebookId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;
  String get relationDocId => '${userId}_$ebookId';

  final ebook = Rxn<PublicEbookModel>();
  final userRelation = Rxn<UserEbookRelationModel>();

  final isLoading = true.obs;
  final isClaiming = false.obs;
  final hasAccess = false.obs;

  StreamSubscription? _ebookSubscription;
  StreamSubscription? _relationSubscription;

  bool get isCurrentUserPremium {
    final user = userController.userData.value;
    if (user == null) return false;
    return user.isPremiumActive || user.subscriptionTier == 'premium';
  }

  // 🔹 VALIDASI KETAT HAK AKSES REAL-TIME SESUAI ATURAN
  bool calculateCurrentAccess() {
    final b = ebook.value;
    if (b == null) return false;

    final user = userController.userData.value;
    if (user == null) return false;

    final rel = userRelation.value;

    // 1. Jika sudah pernah dibeli (purchased), akses berlaku permanen seumur hidup
    final bool isPurchased = rel != null && (rel.accessType == 'purchased' || rel.isPurchased == true || (rel.invoiceId != null && rel.invoiceId!.isNotEmpty));
    if (isPurchased) return true;

    final isPremiumUser = isCurrentUserPremium;

    // 2. Jika buku bertanda isPremium == true:
    if (b.isPremium == true) {
      // User Premium otomatis mendapatkan akses gratis
      return isPremiumUser;
    }

    // 3. Jika buku BUKAN Premium dan GRATIS:
    if (b.isFree == true) {
      return true;
    }

    // 4. Jika buku BUKAN Premium dan BERBAYAR:
    // User Premium maupun Free WAJIB MEMBELI (status 'purchased')
    return false;
  }

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  @override
  void onClose() {
    _ebookSubscription?.cancel();
    _relationSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    _listenToEbookDetail();
    _listenToUserRelation();
    await Future.delayed(const Duration(milliseconds: 250));
    isLoading.value = false;
  }

  void _listenToEbookDetail() {
    _ebookSubscription?.cancel();
    _ebookSubscription = dbRefs.publicEbookRef.doc(ebookId).snapshots().listen(
      (doc) {
        if (doc.exists) {
          ebook.value = PublicEbookModel.fromFirestore(doc);
          hasAccess.value = calculateCurrentAccess();
        }
      },
      onError: (e) => debugPrint('Error listening to ebook detail: $e'),
    );
  }

  void _listenToUserRelation() {
    if (userId == null) {
      hasAccess.value = false;
      userRelation.value = null;
      return;
    }

    _relationSubscription?.cancel();
    _relationSubscription = dbRefs.publicEbookReaderRef.doc(relationDocId).snapshots().listen(
      (doc) {
        if (doc.exists) {
          final rel = UserEbookRelationModel.fromFirestore(doc);
          userRelation.value = rel;
          hasAccess.value = calculateCurrentAccess();
        } else {
          userRelation.value = null;
          hasAccess.value = calculateCurrentAccess();
        }
      },
      onError: (e) => debugPrint('Error checking ebook relation: $e'),
    );
  }

  String formatFileSize(int? bytes) {
    if (bytes == null || bytes <= 0) return 'Edisi Digital';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  // 🔹 PROSES PEMBELIAN E-BOOK VIA GLOBAL CHECKOUT
  void buyEbook(BuildContext context) {
    final user = userController.userData.value;
    if (user == null || user.id == null) {
      _showSimpleDialog(
        context: context,
        title: 'Akses Masuk Diperlukan',
        message: 'Silakan login terlebih dahulu untuk membeli e-book ini.',
      );
      return;
    }

    final book = ebook.value;
    if (book == null) return;

    final price = (book.price ?? 0).toDouble();
    if (price <= 0) return;

    final payload = GlobalCheckoutPayload(
      category: GlobalTransactionCategory.ebook,
      itemId: ebookId,
      itemName: "E-Book: ${book.title}",
      description: "Pembelian Buku Digital: ${book.title ?? 'E-Book'}",
      price: price,
      discountPrice: 0.0,
      itemImage: book.coverImage,
      metadata: {
        'ebook_id': ebookId,
        'title': book.title,
        'author': book.author,
        'user_id': user.id,
      },
    );

    AppRoutes.pushGlobalScreen(
      child: GlobalCheckoutScreen(payload: payload),
    );
  }

  // 🔹 AKSI KETIKA TOMBOL UTAMA DITEKAN
  Future<void> readOrClaimBook(BuildContext context) async {
    final user = userController.userData.value;
    if (user == null || user.id == null) {
      _showSimpleDialog(
        context: context,
        title: 'Akses Masuk Diperlukan',
        message: 'Silakan login terlebih dahulu untuk mengakses e-book ini.',
      );
      return;
    }

    final book = ebook.value;
    if (book == null) return;

    final bool canAccessNow = calculateCurrentAccess();

    // 1. Jika sudah berhak akses (dibeli / member premium pada buku premium / buku gratis)
    if (canAccessNow) {
      if (userRelation.value == null) {
        isClaiming.value = true;
        try {
          final readerDocRef = dbRefs.publicEbookReaderRef.doc(relationDocId);
          final String accessType = (isCurrentUserPremium && book.isPremium == true) ? 'premium' : 'free';

          final newRelation = UserEbookRelationModel(
            id: relationDocId,
            ebookId: ebookId,
            userId: user.id,
            userName: user.name,
            userEmail: user.email,
            accessType: accessType,
            isOwned: true,
            enrolledAt: Timestamp.now(),
            lastOpenedAt: Timestamp.now(),
            readingStatus: 'reading',
            currentPage: 1,
            totalPages: book.totalPages ?? 1,
            progressPercentage: 0.0,
          );

          await readerDocRef.set(newRelation.toFirestore(), SetOptions(merge: true));
          userRelation.value = newRelation;
          hasAccess.value = true;
        } catch (e) {
          debugPrint('Error enrolling ebook: $e');
        } finally {
          isClaiming.value = false;
        }
      }

      _openReaderScreen();
      return;
    }

    // 2. Jika akses terkunci: Tampilkan opsi pembelian / upgrade
    final isPremium = isCurrentUserPremium;

    // KASUS A: Buku Premium dan user Free
    if (book.isPremium == true && !isPremium) {
      if ((book.price ?? 0) > 0) {
        // Tawarkan 2 Opsi: Beli Buku Ini ATAU Langganan Akun Premium
        _showOptionsDialog(
          context: context,
          title: "Buku Premium",
          message: "Buku ini termasuk dalam paket Premium. Anda dapat berlangganan untuk membaca semua buku, atau membeli buku ini saja.",
          onBuyTap: () => buyEbook(context),
          onSubscribeTap: () {
            AppRoutes.pushGlobalScreen(child: const UserSubscriptionScreen());
          },
        );
      } else {
        // Khusus langganan premium
        _showOptionsDialog(
          context: context,
          title: "Akses Premium Diperlukan",
          message: "Buku ini gratis khusus untuk member Premium. Silakan aktifkan langganan Anda untuk mulai membaca.",
          onSubscribeTap: () {
            AppRoutes.pushGlobalScreen(child: const UserSubscriptionScreen());
          },
        );
      }
      return;
    }

    // KASUS B: Buku Berbayar Biasa (Non-Premium)
    // User Premium maupun Free WAJIB beli
    if (book.isFree == false && (book.price ?? 0) > 0) {
      buyEbook(context);
      return;
    }
  }

  void _openReaderScreen() {
    if (userId != null) {
      dbRefs.publicEbookReaderRef
          .doc(relationDocId)
          .update({
            'last_opened_at': FieldValue.serverTimestamp(),
          })
          .catchError((_) {});
    }

    AppRoutes.pushGlobalScreen(
      child: PublicEbookReaderScreen(ebookId: ebookId),
      type: TransitionType.slideFromBottom,
      duration: const Duration(milliseconds: 320),
    );
  }

  void _showOptionsDialog({
    required BuildContext context,
    required String title,
    required String message,
    VoidCallback? onBuyTap,
    VoidCallback? onSubscribeTap,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(fontSize: 12, height: 1.4)),
        actions: [
          if (onBuyTap != null)
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                onBuyTap();
              },
              child: const Text("Beli Buku Ini"),
            ),
          if (onSubscribeTap != null)
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFD97706),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () {
                Navigator.pop(ctx);
                onSubscribeTap();
              },
              child: const Text("Langganan Premium"),
            ),
        ],
      ),
    );
  }

  void _showSimpleDialog({
    required BuildContext context,
    required String title,
    required String message,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
        content: Text(message, style: const TextStyle(fontSize: 12)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Mengerti'),
          ),
        ],
      ),
    );
  }
}
