import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/institutional/department_model.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SupportTicketListController extends GetxController {
  final BuildContext context;
  SupportTicketListController({required this.context});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final items = RxList<SupportTicketModel>([]);
  final departments = RxList<DepartmentModel>([]);
  final students = RxList<UserModel>([]);
  final topics = RxList<SupportTopicModel>([]);
  final stats = RxMap<String, int>({});
  final selectedDepartmentFilter = Rxn<String>();
  final isLoading = RxBool(false);
  final isFetchingMore = RxBool(false);
  final hasMore = RxBool(true);
  DocumentSnapshot? lastDocument;

  final int pageSize = 50;
  final ScrollController scrollController = ScrollController();

  @override
  void onInit() {
    super.onInit();
    fetchDepartments();
    fetchTopics();
    fetchStats();
    fetchTickets();
    scrollController.addListener(_scrollListener);
  }

  @override
  void onClose() {
    scrollController.removeListener(_scrollListener);
    scrollController.dispose();
    super.onClose();
  }

  void _scrollListener() {
    if (scrollController.position.pixels >= scrollController.position.maxScrollExtent - 200 && !isFetchingMore.value && hasMore.value) {
      fetchMoreTickets();
    }
  }

  Future<void> deleteTicket(String ticketId) async {
    try {
      // Check if user is admin
      final user = userController.userData.value;
      if (user?.role != 'admin' && user?.role != 'adminDepartment') {
        AppSnackbar.error(context, 'Only admins can delete tickets');
        return;
      }

      // Delete the ticket from Firestore
      await dbRefs.supportTicketsRef.doc(ticketId).delete();

      // Remove ticket from local list
      items.removeWhere((ticket) => ticket.id == ticketId);

      // Update stats
      await fetchStats();

      AppSnackbar.success(context, 'Ticket deleted successfully');
    } catch (e) {
      AppSnackbar.error(context, 'Failed to delete ticket: $e');
    }
  }

  Future<void> fetchDepartments() async {
    try {
      QuerySnapshot snapshot = await dbRefs.departmentsRef.orderBy('name').get();
      departments.assignAll(snapshot.docs.map((doc) => DepartmentModel.fromFirestore(doc)).toList());
    } catch (e) {
      AppSnackbar.error(context, 'Failed to fetch departments: $e');
    }
  }

  Future<void> addTopic(String name) async {
    try {
      final topicId = DateTime.now().millisecondsSinceEpoch.toString();
      final newTopic = SupportTopicModel(id: topicId, name: name);
      await dbRefs.supportTopicRef.doc(topicId).set(newTopic.toFirestore());
      topics.add(newTopic);
      AppSnackbar.success(context, 'Topic added successfully');
    } catch (e) {
      AppSnackbar.error(context, 'Failed to add topic: $e');
    }
  }

  Future<void> updateTopic(String topicId, String name, String? description) async {
    try {
      final updatedTopic = SupportTopicModel(id: topicId, name: name, description: description);
      await dbRefs.supportTopicRef.doc(topicId).update(updatedTopic.toFirestore());
      final index = topics.indexWhere((t) => t.id == topicId);
      if (index != -1) {
        topics[index] = updatedTopic;
      }
      AppSnackbar.success(context, 'Topic updated successfully');
    } catch (e) {
      AppSnackbar.error(context, 'Failed to update topic: $e');
    }
  }

  Future<void> deleteTopic(String topicId) async {
    try {
      // Check if topic is used in any tickets
      final ticketSnapshot = await dbRefs.supportTicketsRef.where('topic_id', isEqualTo: topicId).limit(1).get();
      if (ticketSnapshot.docs.isNotEmpty) {
        AppSnackbar.error(context, 'Cannot delete topic: It is used in existing tickets');
        return;
      }
      await dbRefs.supportTopicRef.doc(topicId).delete();
      topics.removeWhere((t) => t.id == topicId);
      AppSnackbar.success(context, 'Topic deleted successfully');
    } catch (e) {
      AppSnackbar.error(context, 'Failed to delete topic: $e');
    }
  }

  Future<void> fetchTopics() async {
    try {
      QuerySnapshot snapshot = await dbRefs.supportTopicRef.orderBy('name').get();
      topics.assignAll(snapshot.docs.map((doc) => SupportTopicModel.fromFirestore(doc)).toList());
    } catch (e) {
      AppSnackbar.error(context, 'Failed to fetch topics: $e');
    }
  }

  Future<void> fetchStats() async {
    try {
      final user = userController.userData.value;
      Query query = dbRefs.supportTicketsRef;

      if (user?.role == 'student') {
        query = query.where('student_id', isEqualTo: user!.id);
      } else if (user?.role == 'adminDepartment') {
        final adminDepartments = departments.where((dept) => dept.adminIds.contains(user!.id)).map((dept) => dept.id).toList();
        if (adminDepartments.isNotEmpty) {
          query = query.where('department_id', whereIn: adminDepartments);
        } else {
          stats.clear();
          return;
        }
      }

      QuerySnapshot statsSnapshot = await query.get();
      List<SupportTicketModel> allTickets = statsSnapshot.docs.map((doc) => SupportTicketModel.fromFirestore(doc)).toList();
      _calculateStats(allTickets);
    } catch (e) {
      AppSnackbar.error(context, 'Failed to fetch stats: $e');
    }
  }

  Future<void> fetchTickets() async {
    if (isLoading.value) return;
    isLoading.value = true;

    try {
      final user = userController.userData.value;
      Query query = dbRefs.supportTicketsRef.orderBy('created_at', descending: true).limit(pageSize);

      if (user?.role == 'student') {
        query = query.where('student_id', isEqualTo: user!.id);
      } else if (user?.role == 'admin' || user?.role == 'adminDepartment') {
        if (user?.role == 'adminDepartment') {
          final adminDepartments = departments.where((dept) => dept.adminIds.contains(user!.id)).map((dept) => dept.id).toList();
          if (adminDepartments.isNotEmpty) {
            query = query.where('department_id', whereIn: adminDepartments);
          } else {
            items.clear();
            isLoading.value = false;
            return;
          }
        } else if (user?.role == 'admin' && selectedDepartmentFilter.value != null) {
          query = query.where('department_id', isEqualTo: selectedDepartmentFilter.value);
        }
      }

      QuerySnapshot snapshot = await query.get();
      if (snapshot.docs.isNotEmpty) {
        lastDocument = snapshot.docs.last;
        items.assignAll(snapshot.docs.map((doc) => SupportTicketModel.fromFirestore(doc)).toList());
        hasMore.value = snapshot.docs.length == pageSize;
      } else {
        hasMore.value = false;
      }

      final studentIds = items.map((ticket) => ticket.studentId).toSet().toList();
      if (studentIds.isNotEmpty) {
        students.assignAll(await UserService.getUserByListId(studentIds));
      }
    } catch (e) {
      AppSnackbar.error(context, 'Failed to fetch tickets: $e');
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> fetchMoreTickets() async {
    if (isFetchingMore.value || !hasMore.value) return;
    isFetchingMore.value = true;

    try {
      final user = userController.userData.value;
      Query query = dbRefs.supportTicketsRef.orderBy('created_at', descending: true).startAfterDocument(lastDocument!).limit(pageSize);

      if (user?.role == 'student') {
        query = query.where('student_id', isEqualTo: user!.id);
      } else if (user?.role == 'admin' || user?.role == 'adminDepartment') {
        if (user?.role == 'adminDepartment') {
          final adminDepartments = departments.where((dept) => dept.adminIds.contains(user!.id)).map((dept) => dept.id).toList();
          if (adminDepartments.isNotEmpty) {
            query = query.where('department_id', whereIn: adminDepartments);
          } else {
            isFetchingMore.value = false;
            return;
          }
        } else if (user?.role == 'admin' && selectedDepartmentFilter.value != null) {
          query = query.where('department_id', isEqualTo: selectedDepartmentFilter.value);
        }
      }

      QuerySnapshot snapshot = await query.get();
      if (snapshot.docs.isNotEmpty) {
        lastDocument = snapshot.docs.last;
        items.addAll(snapshot.docs.map((doc) => SupportTicketModel.fromFirestore(doc)).toList());
        hasMore.value = snapshot.docs.length == pageSize;
      } else {
        hasMore.value = false;
      }

      final studentIds = snapshot.docs.map((doc) => SupportTicketModel.fromFirestore(doc).studentId).toSet().toList();
      if (studentIds.isNotEmpty) {
        students.addAll(await UserService.getUserByListId(studentIds));
      }
    } catch (e) {
      AppSnackbar.error(context, 'Failed to fetch more tickets: $e');
    } finally {
      isFetchingMore.value = false;
    }
  }

  Future<void> refreshData() async {
    lastDocument = null;
    items.clear();
    await fetchStats();
    await fetchTickets();
  }

  void _calculateStats(List<SupportTicketModel> tickets) {
    stats.clear();
    stats['open'] = tickets.where((ticket) => ticket.status == 'open').length;
    stats['inProgress'] = tickets.where((ticket) => ticket.status == 'inProgress').length;
    stats['resolved'] = tickets.where((ticket) => ticket.status == 'resolved').length;
    stats['closed'] = tickets.where((ticket) => ticket.status == 'closed').length;
  }

  Color getStatusColor(String status) {
    switch (status) {
      case 'open':
        return Colors.blue;
      case 'inProgress':
        return Colors.orange;
      case 'resolved':
        return Colors.green;
      case 'closed':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }
}
