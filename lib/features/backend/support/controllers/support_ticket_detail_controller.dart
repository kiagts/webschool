import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:skulhub/controller/user_controller.dart';
import 'package:skulhub/models/support_ticket/support_ticket_model.dart';
import 'package:skulhub/models/user/user_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/helpers/app_helper.dart';
import 'package:skulhub/utils/services/storage_service.dart';
import 'package:skulhub/utils/services/user_service.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class SupportTicketDetailController extends GetxController {
  final SupportTicketModel ticket;
  SupportTicketDetailController({required this.ticket});

  final dbRefs = Get.find<FirestoreReferences>();
  final userController = Get.find<UserController>();
  final messages = RxList<SupportMessage>([]);
  final messageController = TextEditingController();
  final fileImage = Rxn<XFile>();
  final selectedStatus = Rx<String?>(null);
  final isLoading = RxBool(false);
  final users = RxMap<String, UserModel>({});
  final firstLoad = RxBool(true);
  DocumentSnapshot? lastDocument; // For pagination

  @override
  void onInit() {
    super.onInit();
    selectedStatus.value = ticket.status;
    _fetchInitialMessages();
    _listenToMessages();
  }

  CollectionReference get _messagesRef => dbRefs.supportTicketsRef.doc(ticket.id).collection('messages');

  Future<void> _fetchInitialMessages() async {
    final snapshot = await _messagesRef.orderBy('sent_at', descending: true).limit(50).get();
    messages.assignAll(snapshot.docs.map((doc) => SupportMessage.fromFirestore(doc)).toList());
    if (snapshot.docs.isNotEmpty) {
      lastDocument = snapshot.docs.last;
    }
    await _fetchUsers();
    firstLoad.value = false; // Set to false after initial load
  }

  void _listenToMessages() {
    _messagesRef.orderBy('sent_at', descending: true).limit(50).snapshots().listen((snapshot) {
      if (!firstLoad.value) {
        // Only update after initial load
        messages.assignAll(snapshot.docs.map<SupportMessage>((doc) => SupportMessage.fromFirestore(doc)).toList());
        if (snapshot.docs.isNotEmpty) {
          lastDocument = snapshot.docs.last;
        }
        _fetchUsers();
      }
    });
  }

  Future<void> fetchMoreMessages() async {
    if (lastDocument == null) return;

    final snapshot = await _messagesRef.orderBy('sent_at', descending: true).startAfterDocument(lastDocument!).limit(50).get();
    final newMessages = snapshot.docs.map((doc) => SupportMessage.fromFirestore(doc)).toList();
    messages.addAll(newMessages);
    if (snapshot.docs.isNotEmpty) {
      lastDocument = snapshot.docs.last;
    }
    await _fetchUsers();
  }

  Future<void> _fetchUsers() async {
    final userIds = messages.map((msg) => msg.senderId).toSet().toList()..add(ticket.studentId);
    final existingUserIds = users.keys.toSet();
    final newUserIds = userIds.where((id) => !existingUserIds.contains(id)).toList();

    if (newUserIds.isNotEmpty) {
      final newUsers = await UserService.getUserByListId(newUserIds);
      for (var user in newUsers) {
        users[user.id!] = user;
      }
    }
  }

  Future<void> sendMessage(BuildContext context) async {
    if (selectedStatus.value == 'closed') {
      AppSnackbar.error(context, AppHelper.translate('ticket_closed'));
      return;
    }
    if (messageController.text.trim().isEmpty && fileImage.value == null) {
      AppSnackbar.error(context, AppHelper.translate('message_or_image_required'));
      return;
    }

    final user = userController.userData.value!;
    String? imageUrl;

    if (fileImage.value != null) {
      final fileName = '${DateTime.now().millisecondsSinceEpoch}.jpg';
      final uploadPath = '${dbRefs.schoolId.value}/support_tickets/${ticket.id}/$fileName';
      final uploadTask = await StorageService.uploadFile(file: fileImage.value!, path: uploadPath, contentType: 'image/jpeg');
      if (uploadTask != null) {
        imageUrl = await uploadTask.ref.getDownloadURL();
      }
    }

    final message = SupportMessage(
      senderId: user.id!,
      message: messageController.text.trim().isEmpty ? 'Image sent' : messageController.text.trim(),
      imageUrl: imageUrl,
      sentAt: Timestamp.now(),
    );

    await _messagesRef.add(message.toFirestore());
    messageController.clear();
    fileImage.value = null;

    await dbRefs.supportTicketsRef.doc(ticket.id).update({
      'updated_at': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateStatus(String newStatus, BuildContext context) async {
    if (newStatus == selectedStatus.value) return;
    isLoading.value = true;

    await dbRefs.supportTicketsRef.doc(ticket.id).update({
      'status': newStatus,
      'updated_at': FieldValue.serverTimestamp(),
    });

    selectedStatus.value = newStatus;

    isLoading.value = false;
  }

  Color getStatusColor(String? status) {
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
