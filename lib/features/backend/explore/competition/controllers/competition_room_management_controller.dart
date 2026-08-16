import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:skulhub/models/marketplace/competition/stage_room_model.dart';
import 'package:skulhub/reference/firebase_reference.dart';
import 'package:skulhub/utils/ui/app_snackbar.dart';

class CompetitionRoomManagementController extends GetxController {
  final String competitionId;
  final String stageId;

  CompetitionRoomManagementController({
    required this.competitionId,
    required this.stageId,
  });

  final dbRefs = Get.find<FirestoreReferences>();
  final isLoading = false.obs;

  Stream<List<StageRoomModel>> getRoomsStream() {
    return dbRefs.publicStageRoomRef(competitionId, stageId).snapshots().map((snapshot) {
      final rooms = snapshot.docs.map((doc) => StageRoomModel.fromFirestore(doc)).toList();

      rooms.sort((a, b) {
        final timeA = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final timeB = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return timeB.compareTo(timeA);
      });

      return rooms;
    });
  }

  // 🔹 Menambahkan BuildContext untuk Snackbar
  Future<void> updateRoomRegistrationStatus(BuildContext context, String roomId, RoomRegistrationStatus newStatus) async {
    isLoading.value = true;
    try {
      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).update({
        'registration_status': StageRoomModel.roomRegistrationStatusString(newStatus),
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Akses arena berhasil diubah menjadi ${newStatus.name.toUpperCase()}');
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> forceStartRoom(BuildContext context, String roomId) async {
    isLoading.value = true;
    try {
      await dbRefs.publicStageRoomRef(competitionId, stageId).doc(roomId).update({
        'status': StageRoomModel.roomStatusString(RoomStatus.playing),
        'started_at': FieldValue.serverTimestamp(),
      });

      if (context.mounted) {
        AppSnackbar.success(context, 'Pertempuran di arena ini telah dimulai secara paksa!');
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackbar.error(context, e.toString());
      }
    } finally {
      isLoading.value = false;
    }
  }
}
