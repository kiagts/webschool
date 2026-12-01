import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:firebase_storage/firebase_storage.dart';

class LearningCenterListController extends GetxController {
  final BuildContext context;
  LearningCenterListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<LearningCenter>([]);
  final displayItems = RxList<LearningCenter>([]);
  final documents = RxList<DocumentSnapshot>([]);
  final searchText = TextEditingController();
  final selectedVisibility = RxnString();
  final visibilityOptions = ['public', 'private'];
  final isLoading = RxBool(false);
  final firstLoading = RxBool(true);
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final totalItems = RxInt(0);
  int pageSize = 10;
  DocumentSnapshot? lastDocument;

  @override
  void onInit() {
    super.onInit();
    getData();
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      // Build base query
      Query query = dbRefs.learningCentersRef.orderBy('name');
      if (selectedVisibility.value != null) {
        query = query.where('visibility', isEqualTo: selectedVisibility.value);
      }
      if (searchText.text.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchText.text.trim().toLowerCase());
      }

      // Fetch total count (Hanya di halaman pertama untuk efisiensi jika memungkinkan, tapi kita biarkan untuk keakuratan)
      if (currentPage.value == 1) {
        QuerySnapshot totalSnapshot = await query.get();
        totalItems.value = totalSnapshot.size;
      }

      // Apply server-side pagination
      Query paginatedQuery = query.limit(pageSize);
      if (lastDocument != null && currentPage.value > 1) {
        paginatedQuery = paginatedQuery.startAfterDocument(lastDocument!);
      }

      QuerySnapshot querySnapshot = await paginatedQuery.get();
      debugPrint('Fetched ${querySnapshot.docs.length} learning centers');

      if (querySnapshot.docs.isNotEmpty) {
        if (currentPage.value == 1) {
          documents.assignAll(querySnapshot.docs);
        } else {
          documents.addAll(querySnapshot.docs);
        }
        lastDocument = querySnapshot.docs.last;
        hasMorePages.value = querySnapshot.docs.length == pageSize;
      } else {
        if (currentPage.value == 1) {
          documents.clear();
          lastDocument = null;
        }
        hasMorePages.value = false;
      }

      List<LearningCenter> newItems = querySnapshot.docs.map((doc) => LearningCenter.fromFirestore(doc)).toList();

      if (currentPage.value == 1) {
        items.assignAll(newItems);
        displayItems.assignAll(newItems);
      } else {
        items.addAll(newItems);
        displayItems.addAll(newItems);
      }
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_fetching_data').toSentenceCase());
      }
    } finally {
      firstLoading.value = false;
      isLoading.value = false;
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    currentPage.value = 1;
    lastDocument = null;
    documents.clear();
    items.clear();
    displayItems.clear();
    // Jika tidak ingin mereset filter saat refresh, komen 2 baris di bawah:
    // searchText.clear();
    // selectedVisibility.value = null;
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData();
    }
  }

  Future<bool> deleteData({required LearningCenter data, required BuildContext context}) async {
    try {
      QuerySnapshot supportTicketsSnapshot = await dbRefs.supportTicketsRef.where('learning_center_id', isEqualTo: data.id).get();

      if (supportTicketsSnapshot.size > 0) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('dependent_data_notification').toSentenceCase());
          return false;
        }
      }

      await dbRefs.learningCentersRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting learning center: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_learning_center').toSentenceCase());
      }
      return false;
    }
  }
}
