import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/models/forum/forum_topic_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';

class TopicsController extends GetxController {
  final dbRefs = Get.find<FirestoreReferences>();
  final topics = RxList<ForumTopicModel>([]);
  final teachers = RxList<UserModel>([]);
  final isLoading = false.obs;

  @override
  void onInit() {
    super.onInit();
    fetchTopics();
    fetchTeachers();
  }

  Future<void> fetchTopics() async {
    try {
      isLoading.value = true;
      QuerySnapshot querySnapshot = await dbRefs.forumTopicRef.get();
      topics.clear();
      topics.addAll(querySnapshot.docs.map((doc) => ForumTopicModel.fromFirestore(doc)).toList());
    } catch (e) {
      debugPrint('Error fetching topics: $e');
      Get.snackbar('Error', 'Failed to load topics: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchTeachers() async {
    try {
      QuerySnapshot querySnapshot = await dbRefs.userRef.where('schoolId', isEqualTo: dbRefs.schoolId.value).where('role', isEqualTo: 'teacher').get();
      teachers.clear();
      teachers.addAll(querySnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList());
    } catch (e) {
      debugPrint('Error fetching teachers: $e');
      Get.snackbar('Error', 'Failed to load teachers: $e');
    }
  }

  Future<void> addTopic({
    required String name,
    required String description,
    required String status,
    String coverImage = '',
  }) async {
    try {
      if (name.trim().isEmpty) {
        Get.snackbar('Error', 'Topic name cannot be empty');
        return;
      }
      final newTopic = ForumTopicModel(
        id: null,
        name: name,
        description: description,
        moderatorIds: [],
        coverImage: coverImage,
        createdAt: Timestamp.now(),
        status: status,
      );
      await dbRefs.forumTopicRef.add(newTopic.toFirestore());
      await fetchTopics(); // Refresh the list
      Get.snackbar('Success', 'Topic added successfully');
    } catch (e) {
      debugPrint('Error adding topic: $e');
      Get.snackbar('Error', 'Failed to add topic: $e');
    }
  }

  Future<void> updateTopic({
    required String id,
    required String name,
    required String description,
    required String status,
    required String coverImage,
  }) async {
    try {
      if (name.trim().isEmpty) {
        Get.snackbar('Error', 'Topic name cannot be empty');
        return;
      }
      final topic = topics.firstWhere((t) => t.id == id);
      final updatedTopic = ForumTopicModel(
        id: id,
        name: name,
        description: description,
        moderatorIds: topic.moderatorIds,
        coverImage: coverImage,
        createdAt: topic.createdAt,
        status: status,
      );
      await dbRefs.forumTopicRef.doc(id).update(updatedTopic.toFirestore());
      await fetchTopics(); // Refresh the list
      Get.snackbar('Success', 'Topic updated successfully');
    } catch (e) {
      debugPrint('Error updating topic: $e');
      Get.snackbar('Error', 'Failed to update topic: $e');
    }
  }

  Future<void> deleteTopic(String id) async {
    try {
      await dbRefs.forumTopicRef.doc(id).delete();
      await fetchTopics(); // Refresh the list
      Get.snackbar('Success', 'Topic deleted successfully');
    } catch (e) {
      debugPrint('Error deleting topic: $e');
      Get.snackbar('Error', 'Failed to delete topic: $e');
    }
  }

  Future<void> updateModerators(String topicId, List<String> moderatorIds) async {
    try {
      await dbRefs.forumTopicRef.doc(topicId).update({'moderator_ids': moderatorIds});
      await fetchTopics(); // Refresh the list
      Get.snackbar('Success', 'Moderators updated successfully');
    } catch (e) {
      debugPrint('Error updating moderators: $e');
      Get.snackbar('Error', 'Failed to update moderators: $e');
    }
  }

  List<UserModel> getModeratorsForTopic(String topicId) {
    final topic = topics.firstWhereOrNull((t) => t.id == topicId);
    if (topic == null) return [];
    return teachers.where((teacher) => topic.moderatorIds.contains(teacher.id)).toList();
  }
}
