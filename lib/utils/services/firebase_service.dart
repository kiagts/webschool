// firebase_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:get/get.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';

class FirebaseService {
  static final FirestoreReferences dbRefs = Get.find<FirestoreReferences>();

  /// Generic method to fetch a list of items by IDs using whereIn with chunking
  static Future<List<T>> getItemsByListId<T>({
    required CollectionReference collectionRef,
    required List<dynamic> listIds,
    required T Function(DocumentSnapshot) fromFirestore,
    String? field, // Default field to query, can be overridden
  }) async {
    // Remove null values and check if list is empty
    listIds.removeWhere((element) => element == null);
    if (listIds.isEmpty) return [];

    // Convert to set to remove duplicates and back to list
    final uniqueIds = listIds.toSet().toList();
    List<T> resultList = [];

    // Chunk the list into groups of 10 (Firestore whereIn limit)
    final chunkedList = AppHelper.chunkList(uniqueIds, 10);

    for (List chunk in chunkedList) {
      // Perform whereIn query for each chunk
      QuerySnapshot querySnapshot = await collectionRef.where(field ?? FieldPath.documentId, whereIn: chunk).get();

      // Map documents to model instances with slight delay for better performance
      resultList.addAll(
        await Future.wait(
          querySnapshot.docs.map((doc) async {
            await Future.delayed(const Duration(microseconds: 1));
            return fromFirestore(doc);
          }),
        ),
      );
    }

    return resultList;
  }

  /// Generic method to fetch a single item by ID
  static Future<T?> getItemById<T>({
    required CollectionReference collectionRef,
    required String id,
    required T Function(DocumentSnapshot) fromFirestore,
  }) async {
    DocumentSnapshot doc = await collectionRef.doc(id).get();
    if (!doc.exists) return null;
    return fromFirestore(doc);
  }
}
