import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/marketplace/addon/addon_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

/// Nilai urut dari dokumen (Timestamp/angka) — query tanpa orderBy, diurutkan di aplikasi.
int _sortValue(DocumentSnapshot d, String field) {
  final dynamic v = (d.data() as Map<String, dynamic>?)?[field];
  if (v is Timestamp) return v.millisecondsSinceEpoch;
  if (v is num) return v.toInt();
  return 0;
}


/// Katalog addon (halaman "Lihat Semua" Lab & Game).
class AddonStoreController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();

  final addons = <AddonModel>[].obs;
  final isLoading = true.obs;
  final subject = 'all'.obs;
  final query = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetch();
  }

  Future<void> fetch() async {
    isLoading.value = true;
    try {
      // tanpa orderBy: urutkan terbaru di aplikasi
      final snap = await dbRefs.addonRef.where('status', isEqualTo: 'published').get();
      final List<DocumentSnapshot> docs = List<DocumentSnapshot>.from(snap.docs)..sort((a, b) => _sortValue(b, 'created_at').compareTo(_sortValue(a, 'created_at')));
      addons.assignAll(docs.map((d) => AddonModel.fromFirestore(d)));
    } catch (e) {
      debugPrint('Addon store: $e');
    } finally {
      isLoading.value = false;
    }
  }

  AddonModel? byId(String id) => addons.firstWhereOrNull((a) => a.id == id);
}
