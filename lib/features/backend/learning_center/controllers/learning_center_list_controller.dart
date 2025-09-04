import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:eva_icons_flutter/eva_icons_flutter.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/config/routes/app_routes.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/shared_components/backend/widget/image_widget.dart';
import 'package:skulhub/utils/helpers/capitalize.dart';
import 'package:skulhub/utils/ui/app_dialog.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';
import 'package:trina_grid/trina_grid.dart';

class LearningCenterListController extends GetxController {
  final BuildContext context;
  LearningCenterListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final items = RxList<LearningCenter>([]);
  final documents = RxList<DocumentSnapshot>([]);
  final selectedVisibility = Rx<String?>(null);
  final visibilityOptions = ['public', 'private'];

  // Pagination and state
  int pageSize = 10;
  final currentPage = 1.obs;
  final hasMorePages = RxBool(false);
  final firstLoading = RxBool(true);
  final isLoading = RxBool(false);
  final totalItems = RxInt(0);
  final stateManager = Rx<TrinaGridStateManager?>(null);
  late final List<TrinaColumn> columns;

  DocumentSnapshot? lastDocument;

  @override
  void onInit() {
    super.onInit();
    _initializeColumns();
    //getData();
  }

  void _initializeColumns() {
    columns = [
      TrinaColumn(
        title: '#',
        field: 'row_number',
        type: TrinaColumnType.number(),
        width: 50,
        textAlign: TrinaColumnTextAlign.center,
        titleTextAlign: TrinaColumnTextAlign.center,
        enableContextMenu: false,
        enableDropToResize: false,
        enableSorting: false,
      ),
      TrinaColumn(
        textAlign: TrinaColumnTextAlign.center,
        titleTextAlign: TrinaColumnTextAlign.center,
        enableContextMenu: false,
        enableDropToResize: false,
        enableSorting: false,
        title: tr('image').toTitleCase(),
        field: 'image',
        type: TrinaColumnType.text(),
        width: 80,
        renderer: (rendererContext) {
          final item = items[rendererContext.rowIdx];
          final imageUrl = item.image ?? '';
          return Center(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: ColoredBox(
                color: Colors.grey.shade300,
                child: SizedBox(
                  width: 40,
                  height: 40,
                  child: imageUrl.isNotEmpty ? ImageWidget(imageUrl: imageUrl) : null,
                ),
              ),
            ),
          );
        },
      ),
      TrinaColumn(
        title: tr('name').toTitleCase(),
        field: 'name',
        type: TrinaColumnType.text(),
        width: 200,
      ),
      TrinaColumn(
        title: tr('description').toTitleCase(),
        field: 'description',
        type: TrinaColumnType.text(),
        width: 300,
      ),
      TrinaColumn(
        title: tr('visibility').toTitleCase(),
        field: 'visibility',
        type: TrinaColumnType.text(),
        width: 150,
        renderer: (rendererContext) {
          final item = items[rendererContext.rowIdx];
          return Text(item.visibility?.toTitleCase() ?? 'Unknown');
        },
      ),
      TrinaColumn(
        textAlign: TrinaColumnTextAlign.left,
        titleTextAlign: TrinaColumnTextAlign.left,
        enableContextMenu: false,
        enableDropToResize: false,
        enableSorting: false,
        title: tr('actions').toTitleCase(),
        field: 'actions',
        type: TrinaColumnType.text(),
        width: 180, // Increased width to accommodate extra button
        renderer: (rendererContext) {
          final item = items[rendererContext.rowIdx];
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                icon: const Icon(EvaIcons.edit, size: 20),
                onPressed: () async {
                  // await AppRoutes.pushGlobalScreen(
                  //   child: LearningCenterFormPage(learningCenter: item),
                  // );
                  // await refreshData();
                },
              ),
              IconButton(
                icon: const Icon(EvaIcons.trash, size: 20),
                onPressed: () {
                  AppDialog.show(
                    context: context,
                    title: tr('delete_confirmation'),
                    content: tr('delete_confirmation'),
                    onConfirm: () async {
                      await deleteData(data: item, context: context);
                      await refreshData();
                    },
                  );
                },
              ),
              IconButton(
                icon: const Icon(EvaIcons.people, size: 20),
                tooltip: tr('manage_admins'),
                onPressed: () async {
                  // await pushScreen(
                  //   context: context,
                  //   widget: ManageLearningCenterAdminPage(learningCenter: item),
                  // );
                  await refreshData();
                },
              ),
            ],
          );
        },
      ),
    ];
  }

  Future<void> getData() async {
    if (isLoading.value) return;
    isLoading.value = true;
    stateManager.value?.setShowLoading(true);

    Query query = dbRefs.learningCentersRef.orderBy('name');
    if (selectedVisibility.value != null) {
      query = query.where('visibility', isEqualTo: selectedVisibility.value);
    }

    QuerySnapshot totalSnapshot = await query.get();
    totalItems.value = totalSnapshot.size;

    Query paginatedQuery = query;
    if (currentPage.value > 1 && lastDocument != null) {
      debugPrint('Page ${currentPage.value}: Starting after document with name=${lastDocument!.get('name')}');
      paginatedQuery = paginatedQuery.startAfterDocument(lastDocument!).limit(pageSize);
    } else {
      debugPrint('Page ${currentPage.value}: Fetching first page');
      paginatedQuery = paginatedQuery.limit(pageSize);
    }

    QuerySnapshot querySnapshot = await paginatedQuery.get();
    debugPrint('Page ${currentPage.value}: Fetched ${querySnapshot.docs.length} documents');

    if (querySnapshot.docs.isNotEmpty) {
      documents.assignAll(querySnapshot.docs);
      lastDocument = querySnapshot.docs.last;
      debugPrint('Last document set: name=${lastDocument!.get('name')}');
      hasMorePages.value = querySnapshot.docs.length == pageSize && (currentPage.value * pageSize < totalItems.value);
      debugPrint('Has more pages: ${hasMorePages.value}, Total: ${totalItems.value}');
    } else {
      documents.clear();
      hasMorePages.value = false;
      debugPrint('No documents found for page ${currentPage.value}');
    }

    List<LearningCenter> tmpData = [];
    for (var document in querySnapshot.docs) {
      LearningCenter data = LearningCenter.fromFirestore(document);
      tmpData.add(data);
      debugPrint('Item: name=${data.name}, visibility=${data.visibility}');
    }

    items.assignAll(tmpData);
    debugPrint('Items after fetch: ${items.length}');
    await updateGridRows();

    firstLoading.value = false;
    isLoading.value = false;
  }

  Future<void> updateGridRows() async {
    if (stateManager.value != null) {
      stateManager.value!.removeAllRows();
      final rows = items.asMap().entries.map((entry) {
        final index = entry.key;
        final item = entry.value;
        final rowNumber = (currentPage.value - 1) * pageSize + index + 1;
        return TrinaRow(
          cells: {
            'row_number': TrinaCell(value: rowNumber),
            'image': TrinaCell(value: item.image ?? ''),
            'name': TrinaCell(value: item.name ?? tr('unknown')),
            'description': TrinaCell(value: item.description ?? tr('unknown')),
            'visibility': TrinaCell(value: item.visibility ?? 'Unknown'),
            'actions': TrinaCell(value: ''),
          },
        );
      }).toList();

      await TrinaGridStateManager.initializeRowsAsync(columns, rows).then((value) {
        stateManager.value!.refRows.assignAll(rows);
        stateManager.value!.setShowLoading(false);
      });
      debugPrint('Grid updated: ${rows.length} rows on page ${currentPage.value}');
    }
  }

  Future<void> refreshData() async {
    firstLoading.value = true;
    isLoading.value = false;
    currentPage.value = 1;
    lastDocument = null;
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
      lastDocument = null;
      getData();
    }
  }

  Future<bool> deleteData({required LearningCenter data, required BuildContext context}) async {
    QuerySnapshot supportTicketsSnapshot = await dbRefs.supportTicketsRef.where('learning_center_id', isEqualTo: data.id).get();

    if (supportTicketsSnapshot.size > 0) {
      if (context.mounted) {
        AppSnackbar.error(context, tr('dependent_data_notification'));
        return false;
      }
    }

    await dbRefs.learningCentersRef.doc(data.id).delete();
    if ((data.image ?? '') != '') {
      await FirebaseStorage.instance.refFromURL(data.image!).delete();
    }
    return true;
  }
}
