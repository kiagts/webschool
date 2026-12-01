import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/co_curriculum/co_curriculum_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';

class CoCurriculumListController extends GetxController {
  final BuildContext context;
  CoCurriculumListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<CoCurriculumModel>([]);
  final displayItems = RxList<CoCurriculumModel>([]);
  final documents = RxList<DocumentSnapshot>([]);

  final searchText = TextEditingController();
  final selectedCategory = RxnString();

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
      Query query = dbRefs.coCurriculumRef.orderBy('name');

      if (selectedCategory.value != null) {
        query = query.where('category', isEqualTo: selectedCategory.value);
      }

      if (searchText.text.trim().isNotEmpty) {
        query = query.where('search_index', arrayContains: searchText.text.trim().toLowerCase());
      }

      if (currentPage.value == 1) {
        QuerySnapshot totalSnapshot = await query.get();
        totalItems.value = totalSnapshot.size;
      }

      Query paginatedQuery = query.limit(pageSize);
      if (lastDocument != null && currentPage.value > 1) {
        paginatedQuery = paginatedQuery.startAfterDocument(lastDocument!);
      }

      QuerySnapshot querySnapshot = await paginatedQuery.get();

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

      List<CoCurriculumModel> newItems = querySnapshot.docs.map((doc) => CoCurriculumModel.fromFirestore(doc)).toList();

      if (currentPage.value == 1) {
        items.assignAll(newItems);
        displayItems.assignAll(newItems);
      } else {
        items.addAll(newItems);
        displayItems.addAll(newItems);
      }
    } catch (e) {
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
    await getData();
  }

  void loadMore() {
    if (hasMorePages.value && !isLoading.value) {
      currentPage.value++;
      getData();
    }
  }

  Future<bool> deleteData({required CoCurriculumModel data, required BuildContext context}) async {
    try {
      QuerySnapshot membersSnapshot = await dbRefs.coCurriculumMembersRef.where('co_curriculum_id', isEqualTo: data.id).limit(1).get();

      if (membersSnapshot.size > 0) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('dependent_data_notification').toSentenceCase());
          return false;
        }
      }

      await dbRefs.coCurriculumRef.doc(data.id).delete();
      return true;
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_data').toSentenceCase());
      }
      return false;
    }
  }
}
