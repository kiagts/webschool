// public_dashboard_controller.dart

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/features/backend/explore/addon/services/addon_manager.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/models/marketplace/competition/public_competition_model.dart';
import 'package:skulhub/models/marketplace/ebook/public_ebook_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

int _sortValue(DocumentSnapshot d, String field) {
  final dynamic v = (d.data() as Map<String, dynamic>?)?[field];
  if (v is Timestamp) return v.millisecondsSinceEpoch;
  if (v is num) return v.toInt();
  return 0;
}

class PublicDashboardController extends GetxController {
  final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  final RxBool isLoading = true.obs;

  final RxList<AddonModel> addonItems = <AddonModel>[].obs;
  final RxList<PublicCompetitionModel> competitionItems = <PublicCompetitionModel>[].obs;
  final RxList<PublicCompetitionModel> popularCompetitions = <PublicCompetitionModel>[].obs;
  final RxList<PublicEbookModel> ebookItems = <PublicEbookModel>[].obs;

  /// Lab & Game unggulan: lab diprioritaskan, lalu berdasarkan jumlah install terbanyak
  List<AddonModel> get featuredAddons {
    final sorted = List<AddonModel>.from(addonItems)
      ..sort((a, b) {
        final int la = a.type == 'lab' ? 0 : 1;
        final int lb = b.type == 'lab' ? 0 : 1;
        if (la != lb) return la.compareTo(lb);
        return b.totalInstalls.compareTo(a.totalInstalls);
      });
    return sorted.take(6).toList();
  }

  /// Daftar kompetisi yang ditampilkan di dashboard (prioritas populer)
  List<PublicCompetitionModel> get displayCompetitions =>
      popularCompetitions.isNotEmpty ? popularCompetitions : competitionItems;

  @override
  void onInit() {
    super.onInit();
    AddonManager.to; // muat daftar addon terpasang di perangkat
    fetchDashboardData();
  }

  Future<void> fetchDashboardData() async {
    isLoading.value = true;
    try {
      await Future.wait([
        _fetchAddons(),
        _fetchCompetitions(),
        _fetchEbooks(),
      ]);
    } catch (e, stack) {
      debugPrint('Error fetching public dashboard data: $e\n$stack');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> _fetchAddons() async {
    try {
      final snap = await dbRefs.addonRef.where('status', isEqualTo: 'published').get();
      final docs = List<DocumentSnapshot>.from(snap.docs)
        ..sort((a, b) => _sortValue(b, 'created_at').compareTo(_sortValue(a, 'created_at')));
      addonItems.assignAll(docs.take(24).map((d) => AddonModel.fromFirestore(d)).toList());
    } catch (e) {
      debugPrint('Error fetching public dashboard addons: $e');
    }
  }

  Future<void> _fetchCompetitions() async {
    try {
      final snap = await dbRefs.publicCompetitionRef.where('status', isEqualTo: 'published').get();
      final latestDocs = List<DocumentSnapshot>.from(snap.docs)
        ..sort((a, b) => _sortValue(b, 'created_at').compareTo(_sortValue(a, 'created_at')));
      competitionItems.assignAll(
        latestDocs.take(6).map((d) => PublicCompetitionModel.fromFirestore(d)).toList(),
      );

      final popularDocs = List<DocumentSnapshot>.from(snap.docs)
        ..sort((a, b) => _sortValue(b, 'total_registered').compareTo(_sortValue(a, 'total_registered')));
      popularCompetitions.assignAll(
        popularDocs.take(5).map((d) => PublicCompetitionModel.fromFirestore(d)).toList(),
      );
    } catch (e) {
      debugPrint('Error fetching public dashboard competitions: $e');
    }
  }

  Future<void> _fetchEbooks() async {
    try {
      final snap = await dbRefs.publicEbookRef.where('status', isEqualTo: 'published').get();
      final docs = List<DocumentSnapshot>.from(snap.docs)
        ..sort((a, b) => _sortValue(b, 'created_at').compareTo(_sortValue(a, 'created_at')));
      ebookItems.assignAll(docs.take(8).map((d) => PublicEbookModel.fromFirestore(d)).toList());
    } catch (e) {
      debugPrint('Error fetching public dashboard ebooks: $e');
    }
  }
}
