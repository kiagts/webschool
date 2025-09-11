import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:skulhub/models/learning_center/learning_center_admission_model.dart';
import 'package:skulhub/models/learning_center/learning_center_feed_post_model.dart';
import 'package:skulhub/models/learning_center/learning_center_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';
import 'package:skulhub/utils/services/storage_service.dart';

class LearningCenterHelper {
  static Future<List<LearningCenter>> getLearningCenters(String query) async {
    final dbRefs = Get.find<FirestoreReferences>();
    QuerySnapshot snapshot = await dbRefs.learningCentersRef.get();
    return snapshot.docs.map((doc) => LearningCenter.fromFirestore(doc)).toList();
  }

  static Future<List<LearningCenter>> getTeacherLearningCenters(String teacherId) async {
    final dbRefs = Get.find<FirestoreReferences>();
    QuerySnapshot snapshot = await dbRefs.learningCentersRef.where('admin_ids', arrayContains: teacherId).get();
    return snapshot.docs.map((doc) => LearningCenter.fromFirestore(doc)).toList();
  }

  static Future<List<LearningCenter>> getStudentLearningCenters(String studentId) async {
    final dbRefs = Get.find<FirestoreReferences>();
    // Fetch admission records for the student
    QuerySnapshot admissionSnapshot = await dbRefs.learningCenterAdmissionRef.where('user_id', isEqualTo: studentId).get();

    if (admissionSnapshot.docs.isEmpty) return [];

    // Get learning center IDs from admissions
    final learningCenterIds = admissionSnapshot.docs.map((doc) => LearningCenterAdmissionModel.fromFirestore(doc).learningCenterId).toList();

    // Fetch learning centers by IDs
    return await FirebaseService.getItemsByListId<LearningCenter>(
      collectionRef: dbRefs.learningCentersRef,
      listIds: learningCenterIds,
      fromFirestore: (doc) => LearningCenter.fromFirestore(doc),
    );
  }

  static Future<List<UserModel>> getStudentByLearningCenters(String lcId) async {
    if (lcId == '') return [];

    final dbRefs = Get.find<FirestoreReferences>();
    // Fetch admission records for the student
    QuerySnapshot admissionSnapshot = await dbRefs.learningCenterAdmissionRef.where('learning_center_id', isEqualTo: lcId).get();

    if (admissionSnapshot.docs.isEmpty) return [];

    // Get learning center IDs from admissions
    final studentIds = admissionSnapshot.docs.map((doc) => LearningCenterAdmissionModel.fromFirestore(doc).userId).toList();

    // Fetch learning centers by IDs
    return await FirebaseService.getItemsByListId<UserModel>(
      collectionRef: dbRefs.userRef,
      listIds: studentIds,
      fromFirestore: (doc) => UserModel.fromFirestore(doc),
    );
  }

  static Future<List<LearningCenter>> getPublicLearningCenters() async {
    final dbRefs = Get.find<FirestoreReferences>();
    QuerySnapshot snapshot = await dbRefs.learningCentersRef.where('visibility', isEqualTo: 'public').get();
    return snapshot.docs.map((doc) => LearningCenter.fromFirestore(doc)).toList();
  }

  static Future<bool> joinLearningCenter(String learningCenterId, String userId) async {
    final dbRefs = Get.find<FirestoreReferences>();
    final docId = '$userId-$learningCenterId';
    final docRef = dbRefs.learningCenterAdmissionRef.doc(docId);

    // Check if admission already exists
    final docSnapshot = await docRef.get();
    if (docSnapshot.exists) {
      return false; // Already joined
    }

    // Create new admission
    final admission = LearningCenterAdmissionModel(
      id: docId,
      userId: userId,
      learningCenterId: learningCenterId,
      admissionStatus: 'active',
      joinAt: Timestamp.now(),
    );
    await docRef.set(admission.toFirestore());
    return true; // Successfully joined
  }

  static Future<void> addFeedPost(String learningCenterId, LearningCenterFeedPost post) async {
    final dbRefs = Get.find<FirestoreReferences>();
    await dbRefs.learningCentersRef.doc(learningCenterId).collection('posts').doc(post.id).set(post.toFirestore(), SetOptions(merge: true));
  }

  static Stream<List<LearningCenterFeedPost>> getFeedPosts(String learningCenterId, {String? filterType}) {
    final dbRefs = Get.find<FirestoreReferences>();
    var query = dbRefs.learningCentersRef.doc(learningCenterId).collection('posts').orderBy('timestamp', descending: true).limit(50);
    if (filterType != null && filterType != 'all') {
      query = query.where('type', isEqualTo: filterType);
    }
    return query.snapshots().map((snapshot) => snapshot.docs.map((doc) => LearningCenterFeedPost.fromFirestore(doc)).toList());
  }

  static Future<String?> uploadMaterial(String learningCenterId, PlatformFile file) async {
    final dbRefs = Get.find<FirestoreReferences>();

    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = file.extension ?? '';

    String uploadPath = '${dbRefs.schoolId.value}/learning_center_materials/$fileName.$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadDocumentFile(file: file, path: uploadPath);

    String? uploadedUrl;

    if (uploadTasks != null) {
      uploadedUrl = await uploadTasks.ref.getDownloadURL();
    }

    return uploadedUrl;
  }

  static Future<String?> uploadImage(String learningCenterId, XFile file) async {
    final dbRefs = Get.find<FirestoreReferences>();
    String fileName = DateTime.now().millisecondsSinceEpoch.toString();
    String extension = '.jpg';
    String uploadPath = '${dbRefs.schoolId.value}/learning_center_posts/$fileName$extension';
    TaskSnapshot? uploadTasks = await StorageService.uploadFile(file: file, path: uploadPath, contentType: 'image/jpeg');

    String? uploadedUrl;
    if (uploadTasks != null) {
      uploadedUrl = await uploadTasks.ref.getDownloadURL();
    }

    return uploadedUrl;
  }

  static String formatTimestamp(Timestamp timestamp) {
    final DateTime date = timestamp.toDate();
    final DateTime now = DateTime.now();

    final DateTime today = DateTime(now.year, now.month, now.day);
    final DateTime yesterday = today.subtract(const Duration(days: 1));

    final DateTime dateOnly = DateTime(date.year, date.month, date.day);

    if (dateOnly == today) {
      // Hari ini → tampilkan jam:menit (24 jam)
      return DateFormat('HH:mm').format(date);
    } else if (dateOnly == yesterday) {
      // Kemarin → tampilkan "Yesterday"
      return 'Yesterday';
    } else {
      // Lewat dari kemarin → tampilkan dd/M/yy
      return DateFormat('dd/M/yy').format(date);
    }
  }
}
