import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/explore_promo_banner_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class ExploreController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  // Promo Banners State
  final activeBanner = 0.obs;
  late final PageController bannerController;
  final promoBanners = <ExplorePromoBannerModel>[
    ExplorePromoBannerModel(
      id: 'promo-1',
      tag: 'FEATURED EVENT',
      title: 'National Innovation Challenge 2026',
      description: 'Daftar dan raih total hadiah puluhan juta rupiah.',
      cta: 'Lihat Kompetisi',
      route: '${AppUrl.explore}/competition',
      bgStart: const Color(0xFF6366F1),
      bgEnd: const Color(0xFF8B5CF6),
      icon: Remix.trophy_line,
    ),
    ExplorePromoBannerModel(
      id: 'promo-3',
      tag: 'E-BOOK PILIHAN',
      title: 'Panduan Praktis Machine Learning Edukasi',
      description: 'Referensi komprehensif bagi guru dan praktisi pendidikan.',
      cta: 'Baca Sekarang',
      route: '${AppUrl.explore}/ebook',
      bgStart: const Color(0xFF10B981),
      bgEnd: const Color(0xFF059669),
      icon: Remix.book_open_line,
    ),
  ].obs;

  // Loading State
  final firstLoading = true.obs;

  // Data Collections (Showcase Utama)
  final competitionItems = <PublicCompetitionModel>[].obs;
  final ebookItems = <PublicEbookModel>[].obs;
  final popularCompetitions = <PublicCompetitionModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    bannerController = PageController();
    fetchExploreItems();
    fetchPopularItems();
  }

  @override
  void onClose() {
    bannerController.dispose();
    super.onClose();
  }

  Future<void> fetchExploreItems() async {
    firstLoading.value = true;
    try {
      await Future.wait([
        _fetchList<PublicCompetitionModel>(
          ref: dbRefs.publicCompetitionRef,
          limit: 6,
          fromDoc: (d) => PublicCompetitionModel.fromFirestore(d),
          onSuccess: (list) => competitionItems.assignAll(list),
        ),
        _fetchList<PublicEbookModel>(
          ref: dbRefs.publicEbookRef,
          limit: 8,
          fromDoc: (d) => PublicEbookModel.fromFirestore(d),
          onSuccess: (list) => ebookItems.assignAll(list),
        ),
      ]);
    } catch (e, stack) {
      debugPrint("Error fetching explore items: $e\n$stack");
    } finally {
      firstLoading.value = false;
    }
  }

  Future<void> _fetchList<T>({
    required CollectionReference ref,
    required int limit,
    required T Function(DocumentSnapshot) fromDoc,
    required void Function(List<T>) onSuccess,
  }) async {
    final snap = await ref.where('status', isEqualTo: 'published').orderBy('created_at', descending: true).limit(limit).get();
    final items = snap.docs.map(fromDoc).toList();
    onSuccess(items);
  }

  Future<void> fetchPopularItems() async {
    try {
      final snap = await dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published').orderBy('total_registered', descending: true).limit(5).get();
      popularCompetitions.assignAll(
        snap.docs.map((d) => PublicCompetitionModel.fromFirestore(d)).toList(),
      );
    } catch (e) {
      debugPrint("Error fetching popular items: $e");
    }
  }
}
