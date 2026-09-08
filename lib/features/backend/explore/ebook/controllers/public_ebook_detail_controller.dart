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

  final ebook = Rxn<PublicEbookModel>();
  final userRelation = Rxn<UserEbookRelationModel>();

  final isLoading = true.obs;
  final isClaiming = false.obs;
  final hasAccess = false.obs;

  StreamSubscription? _ebookSubscription;
  StreamSubscription? _relationSubscription;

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

  // Stream data E-Book
  void _listenToEbookDetail() {
    _ebookSubscription?.cancel();
    _ebookSubscription = dbRefs.publicEbookRef.doc(ebookId).snapshots().listen(
      (doc) {
        if (doc.exists) {
          ebook.value = PublicEbookModel.fromFirestore(doc);
        }
      },
      onError: (e) => debugPrint('Error listening to ebook detail: $e'),
    );
  }

  // Stream status relasi user dengan buku (kepemilikan & progress)
  void _listenToUserRelation() {
    if (userId == null) {
      hasAccess.value = false;
      userRelation.value = null;
      return;
    }

    _relationSubscription?.cancel();
    _relationSubscription = dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(userId).snapshots().listen(
      (doc) {
        if (doc.exists) {
          final rel = UserEbookRelationModel.fromFirestore(doc);
          userRelation.value = rel;
          hasAccess.value = rel.isOwned;
        } else {
          userRelation.value = null;
          hasAccess.value = false;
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

  // AKSI UTAMA: BACA ATAU DAFTAR / KLAIM BUKU
  Future<void> readOrClaimBook(BuildContext context) async {
    final user = userController.userData.value;
    if (user == null || user.id == null) {
      _showSimpleDialog(
        context: context,
        title: 'Akses Masuk Diperlukan',
        message: 'Silakan login ke akun Anda terlebih dahulu untuk membaca buku ini.',
        isSuccess: false,
      );
      return;
    }

    // 1. KONDISI SUDAH PUNYA AKSES / SUDAH BELI: LANGSUNG BUKA READER
    if (hasAccess.value) {
      _openReaderScreen();
      return;
    }

    // 2. KONDISI BUKU BERBAYAR DAN BELUM DIBELI
    final book = ebook.value;
    if (book != null && book.isFree == false) {
      _showSimpleDialog(
        context: context,
        title: 'Buku Berbayar',
        message: 'Silakan selesaikan transaksi pembayaran untuk membuka akses buku ini.',
        isSuccess: false,
      );
      return;
    }

    // 3. KONDISI BUKU GRATIS: REGISTRASI RELASI PERTAMA KALI
    isClaiming.value = true;
    try {
      final readerDocRef = dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(user.id);

      final newRelation = UserEbookRelationModel(
        ebookId: ebookId,
        userId: user.id,
        userName: user.name,
        userEmail: user.email,
        accessType: 'free_claimed',
        isOwned: true,
        enrolledAt: Timestamp.now(),
        lastOpenedAt: Timestamp.now(),
        readingStatus: 'reading',
        currentPage: 1,
        totalPages: book?.totalPages ?? 1,
        progressPercentage: 0.0,
      );

      await readerDocRef.set(newRelation.toFirestore());

      // Update state lokal
      userRelation.value = newRelation;
      hasAccess.value = true;

      // Langsung buka reader screen
      _openReaderScreen();
    } catch (e) {
      debugPrint('Error enrolling ebook: $e');
    } finally {
      isClaiming.value = false;
    }
  }

  // NAVIGASI GLOBAL KE READER MENGGUNAKAN AppRoutes.pushGlobalScreen
  void _openReaderScreen() {
    // Update timestamp terakhir dibuka di latar belakang
    if (userId != null) {
      dbRefs.publicEbookRef
          .doc(ebookId)
          .collection('readers')
          .doc(userId)
          .update({
            'last_opened_at': FieldValue.serverTimestamp(),
          })
          .catchError((_) {});
    }

    // Buka reader layar penuh dari root navigator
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
