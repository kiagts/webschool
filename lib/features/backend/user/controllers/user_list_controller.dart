import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class UserListController extends GetxController {
  final RxString filter;
  final BuildContext context;
  UserListController({required String initialFilter, required this.context}) : filter = initialFilter.obs;

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<UserModel>([]);
  final documents = RxList<DocumentSnapshot>([]);

  // Pagination and state
  int pageSize = 25; // Fixed page size
  final currentPage = 1.obs;
  final hasMorePages = false.obs;
  final firstLoading = true.obs;
  final isLoading = false.obs;
  final totalItems = 0.obs;
  final totalPages = 1.obs; // Added for pagination
  final searchText = TextEditingController();

  final selectedUsers = <String>[].obs; // <-- NEW
  final isBulkDeleting = false.obs; // <-- NEW
  final maxSelection = 20; // <-- NEW

  @override
  void onInit() {
    super.onInit();
    getData();
  }

  void updateFilter(String newFilter) {
    if (filter.value != newFilter) {
      filter.value = newFilter;
      refreshData();
    }
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).orderBy('name'); // Order by name for consistent pagination
      if (filter.value != 'all') {
        query = query.where('role', isEqualTo: filter.value);
      }
      if (searchText.text.isNotEmpty) {
        query = query.where('search_index', arrayContains: searchText.text.toLowerCase().trim());
      }

      // Fetch total count for pagination
      QuerySnapshot totalSnapshot = await query.get();
      totalItems.value = totalSnapshot.size;
      totalPages.value = (totalItems.value / pageSize).ceil(); // Calculate total pages

      // Paginated query
      Query paginatedQuery = query.limit(pageSize);
      if (currentPage.value > 1 && documents.isNotEmpty) {
        debugPrint('Page ${currentPage.value}: Starting after document with name=${documents.last.get('name')}');
        paginatedQuery = paginatedQuery.startAfterDocument(documents.last);
      } else {
        debugPrint('Page ${currentPage.value}: Fetching first page');
      }

      QuerySnapshot querySnapshot = await paginatedQuery.get();
      debugPrint('Page ${currentPage.value}: Fetched ${querySnapshot.docs.length} documents');

      if (querySnapshot.docs.isNotEmpty) {
        documents.assignAll(querySnapshot.docs);
        hasMorePages.value = querySnapshot.docs.length == pageSize && (currentPage.value * pageSize < totalItems.value);
        debugPrint('Has more pages: ${hasMorePages.value}, Total: ${totalItems.value}');
      } else {
        documents.clear();
        hasMorePages.value = false;
        debugPrint('No documents found for page ${currentPage.value}');
      }

      List<UserModel> tmpData = [];
      for (var document in querySnapshot.docs) {
        UserModel data = UserModel.fromFirestore(document);
        if (data.role != 'admin') {
          tmpData.add(data);
        }
        debugPrint('Item: name=${data.name}, role=${data.role}');
      }

      items.assignAll(tmpData);
      debugPrint('Items after fetch: ${items.length}');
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
    documents.clear();
    await getData();
  }

  void nextPage() {
    if (hasMorePages.value) {
      currentPage.value++;
      debugPrint('Navigating to next page: ${currentPage.value}');
      getData();
    } else {
      debugPrint('No more pages to navigate');
    }
  }

  void previousPage() {
    if (currentPage.value > 1) {
      currentPage.value--;
      debugPrint('Navigating to previous page: ${currentPage.value}');
      documents.clear(); // Reset to start from beginning
      getData();
    }
  }

  Future<bool> deleteData({required UserModel data, required BuildContext context}) async {
    try {
      QuerySnapshot admissionSnapshot = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: data.id).get();

      if (admissionSnapshot.size > 0) {
        if (context.mounted) {
          AppSnackbar.error(context, AppHelper.translate('student_has_active_admission').toSentenceCase());
        }
        return false;
      }

      await dbRefs.userRef.doc(data.id).delete();
      if ((data.image ?? '') != '') {
        await FirebaseStorage.instance.refFromURL(data.image!).delete();
      }
      return true;
    } catch (e) {
      debugPrint('Error deleting user: $e');
      if (context.mounted) {
        AppSnackbar.error(context, AppHelper.translate('error_deleting_user').toSentenceCase());
      }
      return false;
    }
  }

  //  Selection helpers (add after deleteData)
  void toggleSelection(String userId) {
    if (selectedUsers.contains(userId)) {
      selectedUsers.remove(userId);
    } else if (selectedUsers.length < maxSelection) {
      selectedUsers.add(userId);
    }
  }

  void clearSelection() => selectedUsers.clear();

  // ──────────────────────────────────────────────────────
  //  Bulk delete (add at the end of the file)
  Future<void> bulkDeleteSelected(BuildContext ctx) async {
    if (selectedUsers.isEmpty || isBulkDeleting.value) return;

    isBulkDeleting.value = true;
    try {
      final batch = FirebaseFirestore.instance.batch();

      // 1. Check for active admissions (same logic as single delete)
      for (final uid in selectedUsers) {
        final admissionSnap = await dbRefs.studentAdmissionRef.where('user_id', isEqualTo: uid).limit(1).get();
        if (admissionSnap.docs.isNotEmpty) {
          if (ctx.mounted) {
            AppSnackbar.error(
              ctx,
              AppHelper.translate('bulk_delete_admission_error').toSentenceCase(),
            );
          }
          isBulkDeleting.value = false;
          return;
        }
      }

      // 2. Delete users + images
      for (final uid in selectedUsers) {
        final userRef = dbRefs.userRef.doc(uid);
        final userSnap = await userRef.get();
        if (userSnap.exists) {
          final user = UserModel.fromFirestore(userSnap);
          batch.delete(userRef);
          if ((user.image ?? '').isNotEmpty) {
            try {
              await FirebaseStorage.instance.refFromURL(user.image!).delete();
            } catch (_) {}
          }
        }
      }

      await batch.commit();

      if (ctx.mounted) {
        AppSnackbar.success(
          ctx,
          AppHelper.translate('bulk_delete_success', args: [selectedUsers.length.toString()]).toSentenceCase(),
        );
      }

      clearSelection();
      await refreshData();
    } catch (e) {
      debugPrint('Bulk delete error: $e');
      if (ctx.mounted) {
        AppSnackbar.error(ctx, '$e');
      }
    } finally {
      isBulkDeleting.value = false;
    }
  }
}
