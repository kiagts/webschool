import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/controller/user_controller.dart';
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

  // 🔹 ID Dokumen Deterministik di koleksi top-level 'ebook_readers'
  String get relationDocId => '${userId}_$ebookId';

  final ebook = Rxn<PublicEbookModel>();
  final userRelation = Rxn<UserEbookRelationModel>();

  final isLoading = true.obs;
  final isClaiming = false.obs;
  final hasAccess = false.obs;

  StreamSubscription? _ebookSubscription;
  StreamSubscription? _relationSubscription;

  // 🔹 CEK STATUS PREMIUM PENGGUNA
  bool get isCurrentUserPremium {
    final user = userController.userData.value;
    if (user == null) return false;

    // -------------------------------------------------------------------------
    // ⚠️ SEMENTARA DI-COMMENT OUT UNTUK TESTING
    // Sebenarnya akun admin & teacher dapat mengakses buku premium,
    // namun sementara dinonaktifkan agar semua role diperlakukan sama sesuai subscriptionTier.
    // -------------------------------------------------------------------------
    // if (user.role == 'admin' || user.role == 'teacher') return true;

    return user.isPremiumActive || user.subscriptionTier == 'premium';
  }

  // 🔹 VALIDASI KETAT HAK AKSES REAL-TIME
  bool calculateCurrentAccess() {
    final b = ebook.value;
    if (b == null) return false;

    final user = userController.userData.value;
    if (user == null) return false;

    final rel = userRelation.value;

    // 1. HANYA jika buku berstatus 'purchased' (dibeli resmi) yang memiliki akses permanen seumur hidup
    final bool isPurchased = rel != null && (rel.accessType == 'purchased' || (rel.invoiceId != null && rel.invoiceId!.isNotEmpty));
    if (isPurchased) return true;

    final isPremiumUser = isCurrentUserPremium;

    // 2. JIKA BUKU BERTANDA isPremium == true:
    if (b.isPremium == true) {
      // 🛑 User WAJIB memiliki status Premium aktif saat ini!
      // Jika akun sekarang Free tier, akses DITOLAK meskipun ada riwayat baca lama di database.
      return isPremiumUser;
    }

    // 3. JIKA BUKU BIASA (BUKAN PREMIUM) & GRATIS:
    if (b.isFree == true) {
      return true; // Boleh diakses oleh user Free maupun Premium
    }

    // 4. JIKA BUKU BERBAYAR BIASA: Wajib berstatus 'purchased'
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

  // 🔹 Mendengarkan data pembaca langsung dari koleksi top-level 'ebook_readers'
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

  String _formatNumber(num? value) {
    if (value == null) return '0';
    return value.toStringAsFixed(0).replaceAll(RegExp(r'\B(?=(\d{3})+(?!\d))'), '.');
  }

  // 🔹 AKSI BACA DENGAN PENCEGAHAN AKSES JIKA BUKAN PREMIUM
  Future<void> readOrClaimBook(BuildContext context) async {
    final user = userController.userData.value;
    if (user == null || user.id == null) {
      _showSimpleDialog(
        context: context,
        title: 'Akses Masuk Diperlukan',
        message: 'Silakan login terlebih dahulu untuk membaca buku ini.',
        isSuccess: false,
      );
      return;
    }

    final book = ebook.value;
    if (book == null) return;

    // ⚠️ SELALU HITUNG ULANG AKSES SECARA REAL-TIME
    final bool canAccessNow = calculateCurrentAccess();

    // 1. JIKA SAAT INI MEMILIKI AKSES VALID
    if (canAccessNow) {
      if (userRelation.value == null) {
        isClaiming.value = true;
        try {
          final readerDocRef = dbRefs.publicEbookReaderRef.doc(relationDocId);

          // accessType: 'premium' jika via paket membership, atau 'free' jika buku gratis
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

    // 2. JIKA AKSES DITOLAK
    final isPremium = isCurrentUserPremium;

    // Kasus A: Buku bertanda isPremium tetapi user adalah Free tier
    if (book.isPremium == true && !isPremium) {
      final hadHistory = userRelation.value != null;
      _showSimpleDialog(
        context: context,
        title: 'Akses Premium Diperlukan',
        message: hadHistory
            ? 'Akun Anda saat ini berada di paket Free. Langganan Premium Anda telah berakhir. Silakan perpanjang paket Premium Anda untuk melanjutkan membaca buku ini.'
            : (book.isFree == true ? 'Buku ini gratis khusus untuk member Premium. Silakan berlangganan akun Premium untuk membaca buku ini.' : 'Buku ini dapat dibaca gratis dengan akun Premium, atau Anda dapat membeli buku ini langsung seharga Rp ${_formatNumber(book.price)}.'),
        isSuccess: false,
      );
      return;
    }

    // Kasus B: Buku berbayar biasa dan belum dibeli
    if (book.isFree == false) {
      _showSimpleDialog(
        context: context,
        title: 'Buku Berbayar',
        message: 'Buku ini berbayar seharga Rp ${_formatNumber(book.price)}. Silakan selesaikan pembelian untuk membuka akses membaca.',
        isSuccess: false,
      );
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

  void _showSimpleDialog({
    required BuildContext context,
    required String title,
    required String message,
    required bool isSuccess,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const primary = Color(0xFF059669);

    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isDark ? Colors.white10 : Colors.black.withOpacity(0.06)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSuccess ? Remix.checkbox_circle_fill : Remix.information_fill,
                    color: isSuccess ? primary : Colors.amber[700],
                    size: 36,
                  ),
                  const SizedBox(height: 14),
                  Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, height: 1.4)),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    height: 38,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('Mengerti', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
