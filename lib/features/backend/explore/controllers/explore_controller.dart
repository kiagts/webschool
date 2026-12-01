import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/explore_promo_banner_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

import '../addon/services/addon_manager.dart';

/// Nilai urut dari dokumen (Timestamp/angka) — query tanpa orderBy, diurutkan di aplikasi.
int _sortValue(DocumentSnapshot d, String field) {
  final dynamic v = (d.data() as Map<String, dynamic>?)?[field];
  if (v is Timestamp) return v.millisecondsSinceEpoch;
  if (v is num) return v.toInt();
  return 0;
}

class ExploreController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  // Promo Banners State
  final activeBanner = 0.obs;
  late final PageController bannerController;
  final promoBanners = <ExplorePromoBannerModel>[
    ExplorePromoBannerModel(
      id: 'promo-lab',
      tag: 'BARU · LAB & GAME',
      title: 'Lab Interaktif Fisika, Kimia, Matematika, Sejarah & Bahasa Inggris',
      description: 'Pasang hanya yang Anda butuhkan — bisa dipakai offline. Khusus member Premium.',
      cta: 'Jelajahi Lab',
      route: '${AppUrl.explore}/addon',
      bgStart: const Color(0xFF6366F1),
      bgEnd: const Color(0xFF0EA5E9),
      icon: Icons.science_rounded,
    ),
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
  final addonItems = <AddonModel>[].obs;
  final addonSubject = 'all'.obs; // filter chip Lab & Game
  final competitionItems = <PublicCompetitionModel>[].obs;
  final ebookItems = <PublicEbookModel>[].obs;
  final popularCompetitions = <PublicCompetitionModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    bannerController = PageController();
    AddonManager.to; // muat daftar addon terpasang di perangkat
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
        _fetchList<AddonModel>(
          ref: dbRefs.addonRef,
          limit: 24,
          fromDoc: (d) => AddonModel.fromFirestore(d),
          onSuccess: (list) => addonItems.assignAll(list),
        ).catchError((e) => debugPrint('Error fetching addons: $e')),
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
    // tanpa orderBy (tidak perlu indeks gabungan); data sedikit → urutkan terbaru di aplikasi
    final snap = await ref.where('status', isEqualTo: 'published').get();
    final List<DocumentSnapshot> docs = List<DocumentSnapshot>.from(snap.docs)..sort((a, b) => _sortValue(b, 'created_at').compareTo(_sortValue(a, 'created_at')));
    final items = docs.take(limit).map(fromDoc).toList();
    onSuccess(items);
  }

  Future<void> fetchPopularItems() async {
    try {
      final snap = await dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published').get();
      final List<DocumentSnapshot> docs = List<DocumentSnapshot>.from(snap.docs)..sort((a, b) => _sortValue(b, 'total_registered').compareTo(_sortValue(a, 'total_registered')));
      popularCompetitions.assignAll(
        docs.take(5).map((d) => PublicCompetitionModel.fromFirestore(d)).toList(),
      );
    } catch (e) {
      debugPrint("Error fetching popular items: $e");
    }
  }
}
