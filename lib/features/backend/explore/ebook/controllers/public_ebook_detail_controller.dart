import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class PublicEbookDetailController extends GetxController {
  final String ebookId;
  PublicEbookDetailController({required this.ebookId});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();

  String? get userId => userController.userData.value?.id;

  final ebook = Rxn<PublicEbookModel>();
  final isLoading = true.obs;
  final isDownloading = false.obs;
  final hasAccess = false.obs;

  StreamSubscription? _ebookSubscription;
  StreamSubscription? _accessSubscription;

  @override
  void onInit() {
    super.onInit();
    _initializeData();
  }

  @override
  void onClose() {
    _ebookSubscription?.cancel();
    _accessSubscription?.cancel();
    super.onClose();
  }

  Future<void> _initializeData() async {
    isLoading.value = true;
    _listenToEbookDetail();
    _listenToUserAccess();

    await Future.delayed(const Duration(milliseconds: 300));
    isLoading.value = false;
  }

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

  void _listenToUserAccess() {
    if (userId == null) return;
    _accessSubscription?.cancel();
    _accessSubscription = dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(userId).snapshots().listen(
      (doc) {
        hasAccess.value = doc.exists;
      },
      onError: (e) => debugPrint('Error checking ebook access: $e'),
    );
  }

  String formatFileSize(int? bytes) {
    if (bytes == null || bytes <= 0) return 'Digital Edition';
    final mb = bytes / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }

  Future<void> readOrClaimBook(BuildContext context) async {
    final user = userController.userData.value;
    if (user == null || user.id == null) {
      _showDialog(
        context: context,
        title: 'Akses Masuk Diperlukan',
        message: 'Silakan login terlebih dahulu untuk membaca e-book ini.',
        isSuccess: false,
      );
      return;
    }

    isDownloading.value = true;
    try {
      final readerRef = dbRefs.publicEbookRef.doc(ebookId).collection('readers').doc(user.id);
      await readerRef.set({
        'user_id': user.id,
        'user_name': user.name,
        'accessed_at': FieldValue.serverTimestamp(),
      });

      hasAccess.value = true;

      if (context.mounted) {
        _showDialog(
          context: context,
          title: 'E-Book Siap Dibaca',
          message: 'Buku digital berhasil ditambahkan ke koleksi bacaan Anda.',
          isSuccess: true,
        );
      }
    } catch (e) {
      debugPrint('Error claiming ebook: $e');
    } finally {
      isDownloading.value = false;
    }
  }

  void _showDialog({
    required BuildContext context,
    required String title,
    required String message,
    required bool isSuccess,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = const Color(0xFF059669);

    showDialog(
      context: context,
      builder: (ctx) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: Material(
            color: Colors.transparent,
            child: Container(
              margin: const EdgeInsets.all(24),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: primary.withOpacity(0.3)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isSuccess ? Remix.checkbox_circle_fill : Remix.error_warning_fill,
                    color: isSuccess ? primary : Colors.red,
                    size: 36,
                  ),
                  const SizedBox(height: 16),
                  Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Text(message, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, height: 1.4)),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: 40,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: primary,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => Navigator.of(ctx).pop(),
                      child: const Text('OK', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
