import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:remixicon_updated/remixicon_updated.dart';
import 'package:skulhub/config/routes/app_url.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/course/public_course_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/models/marketplace/explore_promo_banner_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class ExploreController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  final searchController = TextEditingController();
  final searchScope = 'all'.obs; // 'all', 'competition', 'course', 'ebook'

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
      id: 'promo-2',
      tag: 'NEW COURSE',
      title: 'Fullstack Flutter & AI Development',
      description: 'Kuasai arsitektur modern mobile dan implementasi AI.',
      cta: 'Pelajari Kursus',
      route: '${AppUrl.explore}/course',
      bgStart: const Color(0xFF0EA5E9),
      bgEnd: const Color(0xFF3B82F6),
      icon: Remix.graduation_cap_line,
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

  // Pagination & Loading States
  final firstLoading = true.obs;
  final isFetchingMore = false.obs;
  final hasMore = true.obs;
  final int pageSize = 12;

  DocumentSnapshot? lastCompDoc;
  DocumentSnapshot? lastCourseDoc;
  DocumentSnapshot? lastEbookDoc;

  // Filter States
  final selectedCategory = 'all'.obs; // 'all', 'competition', 'course', 'ebook'
  final selectedSort = 'all'.obs; // 'all', 'free', 'featured', 'popular'

  // Data Collections
  final competitionItems = <PublicCompetitionModel>[].obs;
  final courseItems = <PublicCourseModel>[].obs;
  final ebookItems = <PublicEbookModel>[].obs;
  final popularCompetitions = <PublicCompetitionModel>[].obs;

  @override
  void onInit() {
    super.onInit();
    bannerController = PageController();
    fetchExploreItems(isRefresh: true);
    fetchPopularItems();
  }

  @override
  void onClose() {
    searchController.dispose();
    bannerController.dispose();
    super.onClose();
  }

  void switchCategory(String cat) {
    selectedCategory.value = cat;
    searchScope.value = cat;
    fetchExploreItems(isRefresh: true);
  }

  void updateSearchScope(String scope) {
    searchScope.value = scope;
    if (scope != 'all') selectedCategory.value = scope;
    fetchExploreItems(isRefresh: true);
  }

  Query _buildBaseQuery(CollectionReference ref, {required String type}) {
    Query q = ref.where('status', isEqualTo: 'published');

    final text = searchController.text.trim().toLowerCase();
    if (text.isNotEmpty) {
      List<String> terms = text.split(' ').where((t) => t.isNotEmpty).toList();
      if (terms.length > 10) terms = terms.sublist(0, 10);
      q = q.where('search_index', arrayContainsAny: terms);
    }

    if (selectedCategory.value != 'all') {
      if (selectedSort.value == 'free') {
        q = q.where('is_free', isEqualTo: true).orderBy('created_at', descending: true);
      } else if (selectedSort.value == 'featured') {
        if (type == 'competition') {
          q = q.where('is_premium', isEqualTo: true).orderBy('created_at', descending: true);
        } else {
          q = q.where('is_free', isEqualTo: false).orderBy('created_at', descending: true);
        }
      } else if (selectedSort.value == 'popular' && type == 'competition') {
        q = q.orderBy('total_registered', descending: true);
      } else {
        q = q.orderBy('created_at', descending: true);
      }
    } else {
      q = q.orderBy('created_at', descending: true);
    }
    return q;
  }

  Future<void> fetchExploreItems({bool isRefresh = false}) async {
    if (isFetchingMore.value) return;

    final cat = selectedCategory.value;

    if (isRefresh) {
      firstLoading.value = true;
      hasMore.value = true;
      if (cat == 'all') {
        lastCompDoc = lastCourseDoc = lastEbookDoc = null;
        competitionItems.clear();
        courseItems.clear();
        ebookItems.clear();
      } else if (cat == 'competition') {
        lastCompDoc = null;
        competitionItems.clear();
      } else if (cat == 'course') {
        lastCourseDoc = null;
        courseItems.clear();
      } else if (cat == 'ebook') {
        lastEbookDoc = null;
        ebookItems.clear();
      }
    } else {
      if (!hasMore.value) return;
      isFetchingMore.value = true;
    }

    try {
      if (cat == 'all') {
        await Future.wait([
          _fetchList<PublicCompetitionModel>(
            ref: dbRefs.publicCompetitionRef,
            cursor: lastCompDoc,
            limit: 6,
            fromDoc: (d) => PublicCompetitionModel.fromFirestore(d),
            onSuccess: (list, cursor) {
              lastCompDoc = cursor;
              isRefresh ? competitionItems.assignAll(list) : competitionItems.addAll(list);
            },
            type: 'competition',
          ),
          _fetchList<PublicCourseModel>(
            ref: dbRefs.publicCourseRef,
            cursor: lastCourseDoc,
            limit: 6,
            fromDoc: (d) => PublicCourseModel.fromFirestore(d),
            onSuccess: (list, cursor) {
              lastCourseDoc = cursor;
              isRefresh ? courseItems.assignAll(list) : courseItems.addAll(list);
            },
            type: 'course',
          ),
          _fetchList<PublicEbookModel>(
            ref: dbRefs.publicEbookRef,
            cursor: lastEbookDoc,
            limit: 6,
            fromDoc: (d) => PublicEbookModel.fromFirestore(d),
            onSuccess: (list, cursor) {
              lastEbookDoc = cursor;
              isRefresh ? ebookItems.assignAll(list) : ebookItems.addAll(list);
            },
            type: 'ebook',
          ),
        ]);
        hasMore.value = false;
      } else if (cat == 'competition') {
        final count = await _fetchList<PublicCompetitionModel>(
          ref: dbRefs.publicCompetitionRef,
          cursor: lastCompDoc,
          limit: pageSize,
          fromDoc: (d) => PublicCompetitionModel.fromFirestore(d),
          onSuccess: (list, cursor) {
            lastCompDoc = cursor;
            isRefresh ? competitionItems.assignAll(list) : competitionItems.addAll(list);
          },
          type: 'competition',
        );
        if (count < pageSize) hasMore.value = false;
      } else if (cat == 'course') {
        final count = await _fetchList<PublicCourseModel>(
          ref: dbRefs.publicCourseRef,
          cursor: lastCourseDoc,
          limit: pageSize,
          fromDoc: (d) => PublicCourseModel.fromFirestore(d),
          onSuccess: (list, cursor) {
            lastCourseDoc = cursor;
            isRefresh ? courseItems.assignAll(list) : courseItems.addAll(list);
          },
          type: 'course',
        );
        if (count < pageSize) hasMore.value = false;
      } else if (cat == 'ebook') {
        final count = await _fetchList<PublicEbookModel>(
          ref: dbRefs.publicEbookRef,
          cursor: lastEbookDoc,
          limit: pageSize,
          fromDoc: (d) => PublicEbookModel.fromFirestore(d),
          onSuccess: (list, cursor) {
            lastEbookDoc = cursor;
            isRefresh ? ebookItems.assignAll(list) : ebookItems.addAll(list);
          },
          type: 'ebook',
        );
        if (count < pageSize) hasMore.value = false;
      }
    } catch (e, stack) {
      debugPrint("Error fetching explore items: $e\n$stack");
    } finally {
      firstLoading.value = false;
      isFetchingMore.value = false;
    }
  }

  Future<int> _fetchList<T>({
    required CollectionReference ref,
    required DocumentSnapshot? cursor,
    required int limit,
    required T Function(DocumentSnapshot) fromDoc,
    required void Function(List<T>, DocumentSnapshot?) onSuccess,
    required String type,
  }) async {
    Query q = _buildBaseQuery(ref, type: type);
    if (cursor != null) q = q.startAfterDocument(cursor);
    q = q.limit(limit);

    final snap = await q.get();
    if (snap.docs.isNotEmpty) {
      final items = snap.docs.map(fromDoc).toList();
      onSuccess(items, snap.docs.last);
      return snap.docs.length;
    }
    return 0;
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
