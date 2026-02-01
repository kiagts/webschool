import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/question/question_group_model.dart';
import 'package:skulhub/models/question/question_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/firebase_service.dart';

class OnlineQuestionManagementController extends GetxController {
  final BuildContext context;
  final dbRefs = Get.find<FirestoreReferences>();
  final UserModel? user = Get.find<UserController>().userData.value;

  final RxList<String> addedQuestionIds = <String>[].obs;
  final RxList<QuestionModel> addedQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> availableQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> displayQuestions = <QuestionModel>[].obs;
  final RxList<QuestionModel> displayAddedQuestions = <QuestionModel>[].obs;

  final Rxn<QuestionGroupModel> selectedQuestionGroup = Rxn<QuestionGroupModel>();
  final RxList<QuestionGroupModel> questionGroups = <QuestionGroupModel>[].obs;
  final RxList<UserModel> teachers = <UserModel>[].obs;

  final RxBool isLoading = false.obs;
  final RxInt totalItems = 0.obs;
  final RxInt totalAddedItems = 0.obs;

  final RxInt currentPage = 1.obs;
  final RxInt currentAddedPage = 1.obs;
  final RxBool hasMorePages = false.obs;
  final RxBool hasMoreAddedPages = false.obs;

  final int pageSize = 20;
  final int addedPageSize = 30;

  final RxString searchQuery = ''.obs;
  String _lastSearchQuery = '';

  OnlineQuestionManagementController({required this.context});

  @override
  void onInit() {
    super.onInit();
    searchQuery.listen((query) {
      if (query != _lastSearchQuery) {
        _lastSearchQuery = query;
        currentPage.value = 1;
        displayQuestions.clear();
        updateDisplayQuestions();
      }
    });
  }

  void initializeQuestions(List<dynamic> questionIds) {
    addedQuestionIds.assignAll(
      questionIds.whereType<String>().toList(),
    );
    _fetchAddedQuestions();
  }

  Future<void> _fetchAddedQuestions() async {
    addedQuestions.clear();
    questionGroups.clear();
    isLoading.value = true;

    try {
      if (addedQuestionIds.isNotEmpty) {
        addedQuestions.assignAll(
          await FirebaseService.getItemsByListId<QuestionModel>(
            collectionRef: dbRefs.questionRef,
            listIds: addedQuestionIds,
            fromFirestore: (doc) => QuestionModel.fromFirestore(doc),
          ),
        );
      }
      totalAddedItems.value = addedQuestions.length;
      await updateDisplayAddedQuestions();

      // Fetch question groups based on added questions
      List<String> groupIds = addedQuestions.map((question) => question.groupId ?? '').where((id) => id.isNotEmpty).toSet().toList();
      if (groupIds.isNotEmpty) {
        final existingGroupIds = questionGroups.map((group) => group.id).toSet();
        final newGroupIds = groupIds.where((id) => !existingGroupIds.contains(id)).toList();
        if (newGroupIds.isNotEmpty) {
          final newGroups = await FirebaseService.getItemsByListId<QuestionGroupModel>(
            collectionRef: dbRefs.questionGroupRef,
            listIds: newGroupIds,
            fromFirestore: (doc) => QuestionGroupModel.fromFirestore(doc),
          );
          questionGroups.addAll(newGroups);
        }
      }
    } catch (e) {
      debugPrint('Error fetching question groups: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> fetchAvailableQuestions() async {
    if (isLoading.value || selectedQuestionGroup.value == null) return;
    isLoading.value = true;

    try {
      Query query = dbRefs.questionRef;
      query = query.where('group_id', isEqualTo: selectedQuestionGroup.value!.id);

      // Filter by teacher if not admin (standard logic)
      if (user?.role == 'teacher') {
        query = query.where('author_id', isEqualTo: user?.id);
      }

      QuerySnapshot querySnapshot = await query.get();
      availableQuestions.assignAll(querySnapshot.docs.map<QuestionModel>((doc) => QuestionModel.fromFirestore(doc)).toList());

      // Sort by newest
      availableQuestions.sort((a, b) {
        final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime);
      });

      totalItems.value = availableQuestions.length;
      await updateDisplayQuestions();

      // Fetch teacher details for display
      List<String> teacherIds = availableQuestions.map((item) => item.authorId ?? '').where((id) => id.isNotEmpty).toSet().toList();
      if (teacherIds.isNotEmpty) {
        final existingTeacherIds = teachers.map((teacher) => teacher.id).toSet();
        final newTeacherIds = teacherIds.where((id) => !existingTeacherIds.contains(id)).toList();
        if (newTeacherIds.isNotEmpty) {
          final newTeachers = await FirebaseService.getItemsByListId<UserModel>(
            collectionRef: dbRefs.userRef,
            listIds: newTeacherIds,
            fromFirestore: (doc) => UserModel.fromFirestore(doc),
          );
          teachers.addAll(newTeachers);
        }
      }
    } catch (e) {
      debugPrint('Error fetching questions: $e');
    } finally {
      isLoading.value = false;
      update();
    }
  }

  Future<void> updateDisplayQuestions() async {
    List<QuestionModel> filteredQuestions = availableQuestions;
    if (searchQuery.value.trim().isNotEmpty) {
      final query = searchQuery.value.trim().toLowerCase();
      filteredQuestions = availableQuestions.where((item) {
        final questionContent = item.questionContent ?? [];
        for (var content in questionContent) {
          if (content is Map<String, dynamic> && content['type'] == 'text') {
            final data = content['data'] as String? ?? '';
            if (data.toLowerCase().contains(query)) {
              return true;
            }
          }
        }
        return false;
      }).toList();
    }

    final startIndex = (currentPage.value - 1) * pageSize;
    final endIndex = startIndex + pageSize;
    final newItems = filteredQuestions.take(endIndex).skip(startIndex).toList();

    if (currentPage.value == 1) {
      displayQuestions.assignAll(newItems);
    } else {
      displayQuestions.addAll(newItems);
    }
    hasMorePages.value = endIndex < filteredQuestions.length;
    update();
  }

  Future<void> updateDisplayAddedQuestions() async {
    final startIndex = (currentAddedPage.value - 1) * addedPageSize;
    final endIndex = startIndex + addedPageSize;
    final newItems = addedQuestions.take(endIndex).skip(startIndex).toList();

    if (currentAddedPage.value == 1) {
      displayAddedQuestions.assignAll(newItems);
    } else {
      displayAddedQuestions.addAll(newItems);
    }
    hasMoreAddedPages.value = endIndex < addedQuestions.length;
    update();
  }

  void loadMore() {
    if (hasMorePages.value) {
      currentPage.value++;
      updateDisplayQuestions();
    }
  }

  void loadMoreAddedQuestions() {
    if (hasMoreAddedPages.value) {
      currentAddedPage.value++;
      updateDisplayAddedQuestions();
    }
  }

  void addQuestion(QuestionModel question) {
    if (!addedQuestionIds.contains(question.id)) {
      addedQuestionIds.add(question.id);
      addedQuestions.add(question);
      totalAddedItems.value = addedQuestions.length;
      updateDisplayAddedQuestions();

      if (question.groupId != null && !questionGroups.any((group) => group.id == question.groupId)) {
        _fetchQuestionGroup(question.groupId!);
      }
    }
  }

  void removeQuestion(String questionId) {
    addedQuestionIds.remove(questionId);
    addedQuestions.removeWhere((q) => q.id == questionId);
    totalAddedItems.value = addedQuestions.length;
    updateDisplayAddedQuestions();
  }

  Future<void> _fetchQuestionGroup(String groupId) async {
    try {
      DocumentSnapshot doc = await dbRefs.questionGroupRef.doc(groupId).get();
      if (doc.exists) {
        questionGroups.add(QuestionGroupModel.fromFirestore(doc));
      }
    } catch (e) {
      debugPrint('Error fetching question group $groupId: $e');
    }
  }

  Future<void> refreshData() async {
    currentPage.value = 1;
    currentAddedPage.value = 1;
    availableQuestions.clear();
    displayQuestions.clear();
    displayAddedQuestions.clear();
    teachers.clear();
    await fetchAvailableQuestions();
    await _fetchAddedQuestions();
  }
}
